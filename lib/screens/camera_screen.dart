import 'dart:async';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../services/ai_photo_service.dart';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/app_state.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../pose/guidance.dart';
import '../pose/pose_math.dart';
import '../pose/pose_models.dart';
import '../pose/session_controller.dart';
import '../services/pose_service.dart';
import '../shared/skeleton_painter.dart';
import '../shared/widgets.dart';
import 'photo_screens.dart';

/// Normal Guided Capture only needs this much match (in %) to take a photo.
/// Change this number to make normal capture easier or stricter.
const double kNormalMinMatch = 30;

String cameraErrorMessage(String code) {
  if (code.startsWith('CameraAccess')) {
    return 'Camera permission is off. Enable it in Android Settings > Apps > PoseMatch Camera > Permissions, then tap Retry.';
  }
  return 'The camera could not start ($code). Close other camera apps and tap Retry.';
}

class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key, required this.inspiration, required this.mode});
  final Inspiration inspiration;
  final CaptureMode mode;

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> with WidgetsBindingObserver {
  late final AppState _app;
  final _detector = LivePoseDetector();
  CameraController? _camera;
  List<CameraDescription> _cameras = [];
  bool _front = true;
  bool _opening = false;
  String? _error;

  late final PoseData _targetPose;
  late final Map<Feature, double> _originalTarget;
  late Map<Feature, double> _target;
  late SessionController _session;
  late String _sessionId;
  DateTime _startedAt = DateTime.now();
  bool _recorded = false;

  Timer? _ticker;
  final _clock = Stopwatch();
  bool _busy = false;
  int _lastFrame = 0;
  PoseData? _pose;
  DateTime _poseAt = DateTime.fromMillisecondsSinceEpoch(0);
  MatchResult? _match;
  Map<Feature, double> _bestAngles = {};
  double _bestScore = 0;
  double _light = 128;
  String _hint = 'Tap Start when you are ready';
  final List<Photo> _taken = [];

  // The AI edit starts early in the session, so it is ready at the end.
  Future<AiResult?>? _aiJob;
  bool _aiDone = false;
  String? _aiError;

  /// Normal capture is lenient: a partial pose still counts.
  bool get _lenient => widget.mode != CaptureMode.smart;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    _app = AppScope.read(context);
    _front = _app.settings.frontCamera;
    _targetPose = _app.settings.mirrorPose
        ? widget.inspiration.pose.mirrored()
        : widget.inspiration.pose;
    _originalTarget = extractAngles(_targetPose);
    _newSession();
    _openCamera();
    _maybeShowTips();
    AiPhotoService.load();
  }

  void _newSession() {
    final s = _app.settings;
    _target = _originalTarget;
    _session = SessionController(
      mode: widget.mode,
      threshold: widget.mode == CaptureMode.smart
          ? s.smartThreshold
          : (s.normalThreshold < kNormalMinMatch
          ? s.normalThreshold
          : kNormalMinMatch),
      countdownSeconds: s.countdown,
      autoCapture: s.autoCapture,
    );
    _sessionId = DateTime.now().microsecondsSinceEpoch.toString();
    _taken.clear();
    _aiJob = null;
    _aiDone = false;
    _aiError = null;
    _bestAngles = {};
    _bestScore = 0;
    _recorded = false;
  }

  Future<void> _showTips() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _TipsSheet(),
  );

  /// Shows the tips once, the first time the camera is opened.
  Future<void> _maybeShowTips() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool('camera_tips_seen') ?? false) return;
      await Future<void>.delayed(const Duration(milliseconds: 600));
      if (!mounted) return;
      await _showTips();
      await prefs.setBool('camera_tips_seen', true);
    } catch (_) {
      // Tips are a bonus: never block the camera because of them.
    }
  }

  Future<void> _confirmExit() async {
    if (!_session.running && !_session.capturePending) {
      Navigator.pop(context);
      return;
    }
    final aiPending = _session.isSmart && !_session.aiTaken;
    final leave = await confirm(
      context,
      'End this session?',
      aiPending
          ? "Your AI photo has not been taken yet. If you leave now, it will not use up one of today's AI photos."
          : (_taken.isEmpty
          ? 'You have not taken any photos yet.'
          : 'Your ${_taken.length} photos are already saved.'),
    );
    if (leave && mounted) Navigator.pop(context);
  }

  Future<void> _openCamera() async {
    if (_opening) return;
    _opening = true;
    try {
      if (_cameras.isEmpty) _cameras = await availableCameras();
      if (_cameras.isEmpty) throw CameraException('NoCamera', 'No camera found');
      final wanted = _front ? CameraLensDirection.front : CameraLensDirection.back;
      final description = _cameras.firstWhere((c) => c.lensDirection == wanted,
          orElse: () => _cameras.first);
      _front = description.lensDirection == CameraLensDirection.front;
      final controller = CameraController(
        description,
        _app.settings.highQuality ? ResolutionPreset.veryHigh : ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.nv21,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      await controller.startImageStream(_onFrame);
      setState(() {
        _camera = controller;
        _error = null;
      });
    } on CameraException catch (e) {
      if (mounted) setState(() => _error = cameraErrorMessage(e.code));
    } finally {
      _opening = false;
    }
  }

  Future<void> _closeCamera() async {
    final c = _camera;
    _camera = null;
    if (mounted) setState(() {});
    await c?.dispose();
  }

  Future<void> _onFrame(CameraImage image) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final c = _camera;
    // Skip frames while busy: at most about 10 detections per second.
    if (_busy || c == null || now - _lastFrame < 100) return;
    _busy = true;
    _lastFrame = now;
    try {
      _light = brightness(image);
      final pose = await _detector.process(image, c.description, c.value.deviceOrientation);
      if (!mounted) return;
      setState(() {
        _pose = pose;
        if (pose == null) {
          _match = null;
        } else {
          _poseAt = DateTime.now();
          final match = comparePose(_target, extractAngles(pose),
              strictness: _app.settings.strictness);
          _match = match;
          if (!_session.adapted &&
              _session.phase == SessionPhase.guiding &&
              match.usable &&
              match.score > _bestScore) {
            _bestScore = match.score;
            _bestAngles = extractAngles(pose);
          }
        }
      });
    } catch (e) {
      if (mounted) setState(() => _hint = 'Pose detection problem: $e');
    } finally {
      _busy = false;
    }
  }

  void _start() {
    if (widget.mode == CaptureMode.smart && _app.aiRemainingToday <= 0) {
      showMessage(
        context,
        "You have used all ${SessionController.dailyAiLimit} AI photos for today. "
            'The limit resets tomorrow. Normal Guided Capture is still available.',
      );
      return;
    }
    setState(_newSession);
    _startedAt = DateTime.now();
    _handle(_session.start());
    _clock
      ..reset()
      ..start();
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 200), (_) => _tick());
  }

  void _tick() {
    final dt = _clock.elapsedMicroseconds / 1e6;
    _clock.reset();
    if (!mounted || _camera == null) return;
    // Pause while another screen (such as the photos) is on top.
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    final fresh = DateTime.now().difference(_poseAt) < const Duration(milliseconds: 800);
    final match = fresh ? _match : null;
    // Smart mode: a person who is seen but not fully visible counts as 0.
    // Normal mode: a partial pose keeps its real score, so even a small
    // match can trigger the photo.
    final score = match == null
        ? null
        : (match.usable || _lenient ? match.score : 0.0);
    final events = _session.advance(dt, score);
    _handle(events);
    if (_session.running &&
        !_session.capturePending &&
        _session.countdownValue == null &&
        events.isEmpty) {
      _coach(match);
    }
    setState(() {});
  }

  void _coach(MatchResult? match) {
    final String text;
    if (match == null) {
      text = 'Step into the frame so I can see you';
    } else if (!match.usable && !_lenient) {
      text = 'Move back until your whole pose is visible (${(match.coverage * 100).round()}% seen)';
    } else if (_light < 50) {
      text = 'The light is low. Face a brighter area';
    } else if (match.score >= _session.threshold) {
      text = 'Your pose is great. Hold it';
    } else {
      text = framingInstruction(_targetPose, _pose!) ??
          jointInstruction(match) ??
          'Your pose is almost perfect';
    }
    _hint = text;
    _app.voice.say(text);
  }

  void _handle(List<SessionEvent> events) {
    for (final e in events) {
      switch (e.type) {
        case EventType.say:
          _hint = e.text;
          _app.voice.say(e.text, important: true);
        case EventType.countdown:
        // The first number follows the spoken message without cutting it.
          if (e.number < _session.countdownSeconds) {
            _app.voice.say('${e.number}', important: true);
          }
          HapticFeedback.selectionClick();
        case EventType.adapt:
          _target = adaptTarget(_originalTarget, _bestAngles);
          _hint = e.text;
          _app.voice.say(e.text, important: true);
        case EventType.capture:
          _takePhoto(ai: false);
        case EventType.simple:
          _hint = 'Quick photo!';
          _takePhoto(ai: false);
        case EventType.ai:
          _takePhoto(ai: true);
        case EventType.finished:
          _finish(e.text);
      }
    }
  }

  void _showAiDialog() {
    if (!mounted) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(children: [
            CircularProgressIndicator(),
            SizedBox(width: 20),
            Expanded(
              child: Text('Creating your AI photo…\nThis can take up to a minute.'),
            ),
          ]),
        ),
      ),
    );
  }

  void _closeAiDialog() {
    if (mounted) Navigator.of(context).pop();
  }

  Future<String> _saveBytes(List<int> bytes, String ext, String id) async {
    final dir = await getTemporaryDirectory();
    final tmp = File('${dir.path}/ai_$id.$ext');
    await tmp.writeAsBytes(bytes);
    final name = await _app.storage.importFile(tmp.path, 'photo_${id}_ai.$ext');
    try {
      await tmp.delete();
    } catch (_) {}
    return name;
  }

  /// Starts the AI edit in the background. It never throws.
  Future<AiResult?> _startAiJob(String photoName) {
    _aiDone = false;
    _aiError = null;
    return AiPhotoService.reshape(
      person: _app.fileOf(photoName),
      reference: _app.settings.mirrorPose ? null : _app.fileOf(widget.inspiration.file),
      targetPose: _targetPose,
      inspirationFile: _app.fileOf(widget.inspiration.file),
      mirror: _app.settings.mirrorPose,
    ).then<AiResult?>((r) {
      _aiDone = true;
      return r;
    }, onError: (Object e) {
      _aiDone = true;
      final text = e.toString().replaceFirst('Exception: ', '');
      _aiError = text.length > 200 ? text.substring(0, 200) : text;
      return null;
    });
  }

  Future<void> _takePhoto({required bool ai}) async {
    final c = _camera;
    if (c == null) {
      _handle(_session.captureFailed(ai: ai));
      return;
    }
    final match = _match;
    final angles = _pose == null ? <Feature, double>{} : extractAngles(_pose!);
    try {
      if (c.value.isStreamingImages) await c.stopImageStream();
      final shot = await c.takePicture();
      HapticFeedback.mediumImpact();
      final id = DateTime.now().microsecondsSinceEpoch.toString();
      // The camera file is copied byte for byte: no filters or edits.
      final name = await _app.storage.importFile(shot.path, 'photo_$id.jpg');
      final score = match?.score ?? 0;

      Photo build(String photoId, String file, bool isAi) => Photo(
        id: photoId,
        file: file,
        inspirationId: widget.inspiration.id,
        sessionId: _sessionId,
        mode: widget.mode,
        score: score,
        fullMatch: score >= _session.threshold,
        target: _target,
        user: angles,
        createdAt: DateTime.now(),
        ai: isAi,
      );

      Photo? edited;
      String? failure;
      if (widget.mode == CaptureMode.smart && AiPhotoService.available) {
        // The first photo of the session starts the AI edit in the
        // background, so it is usually ready by the end.
        _aiJob ??= _startAiJob(name);
        if (ai) {
          final job = _aiJob!;
          final waiting = !_aiDone;
          if (waiting) _showAiDialog();
          try {
            final result = await job;
            if (result != null) {
              final editedName = await _saveBytes(result.bytes, result.ext, id);
              edited = build('${id}_ai', editedName, true);
            } else {
              failure = _aiError ?? 'unknown problem';
            }
          } catch (e) {
            final text = e.toString().replaceFirst('Exception: ', '');
            failure = text.length > 200 ? text.substring(0, 200) : text;
          } finally {
            if (waiting) _closeAiDialog();
          }
        }
      }

      // The real photo is always kept. It is the "AI photo" only when no
      // edit could be made.
      final original = build(id, name, ai && edited == null);
      await _app.addPhoto(original);
      _taken.add(original);
      if (edited != null) {
        await _app.addPhoto(edited);
        _taken.add(edited);
      }
      if (ai && (edited != null || !AiPhotoService.available)) {
        await _app.recordAiPhoto();
      }
      if (failure != null && mounted) {
        showMessage(context,
            'The AI edit did not work, so your real photo was saved instead. ($failure)');
      }
      _handle(_session.captureSucceeded(ai: ai));
    } catch (e) {
      _handle(_session.captureFailed(ai: ai));
      _hint = 'Capture failed: $e';
    } finally {
      if (mounted && identical(_camera, c) && !c.value.isStreamingImages) {
        try {
          await c.startImageStream(_onFrame);
        } on CameraException catch (e) {
          if (mounted) setState(() => _error = cameraErrorMessage(e.code));
        }
      }
      if (mounted) setState(() {});
    }
  }

  void _shutter() {
    // If the shutter still does nothing, requestManualCapture() in
    // session_controller.dart is refusing below the threshold.
    if (_session.requestManualCapture()) {
      _takePhoto(ai: false);
    }
  }

  Future<void> _record() async {
    if (_recorded || _session.phase == SessionPhase.idle) return;
    _recorded = true;
    await _app.addSession(SessionRecord(
      id: _sessionId,
      inspirationId: widget.inspiration.id,
      mode: widget.mode,
      startedAt: _startedAt,
      captures: _taken.length,
      bestScore: _bestScore,
      adapted: _session.adapted,
    ));
  }

  Future<void> _finish(String message) async {
    _ticker?.cancel();
    _hint = message;
    _app.voice.say(message, important: true);
    await _record();
    if (_taken.isNotEmpty && mounted) await _openResults();
  }

  Future<void> _openResults() async {
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ResultsScreen(
            photos: List.of(_taken), inspiration: widget.inspiration)));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) {
      _clock.stop();
      _app.voice.stop();
      if (!_opening) _closeCamera();
    } else if (state == AppLifecycleState.resumed) {
      if (_camera == null && _error == null) _openCamera();
      if (_session.running) {
        _clock
          ..reset()
          ..start();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    _app.voice.stop();
    final camera = _camera;
    _camera = null;
    camera?.dispose();
    _detector.close();
    SystemChrome.setPreferredOrientations([]);
    // Saving notifies listeners, which is not allowed while disposing.
    Future.microtask(_record);
    super.dispose();
  }

  Widget _chip(String text, {Color? color}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    decoration: BoxDecoration(
      color: color ?? Colors.black.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(30),
    ),
    child: Text(text,
        style: TextStyle(
            color: color == null ? Colors.white : Brand.ink,
            fontWeight: FontWeight.w700)),
  );

  Widget _matchBar(double score, bool matched) {
    final need = _session.threshold;
    final color = matched ? Brand.good : (score >= need - 15 ? Brand.close : Brand.off);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('Pose match ${score.round()}%',
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
          const Spacer(),
          Text('Needs ${need.round()}%',
              style: const TextStyle(color: Colors.white70, fontSize: 13)),
        ]),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: (score / 100).clamp(0.0, 1.0).toDouble(),
            minHeight: 10,
            backgroundColor: Colors.white24,
            color: color,
          ),
        ),
        const SizedBox(height: 6),
        const Text.rich(TextSpan(
          style: TextStyle(color: Colors.white70, fontSize: 11),
          children: [
            TextSpan(text: '● ', style: TextStyle(color: Brand.good)),
            TextSpan(text: 'Good    '),
            TextSpan(text: '● ', style: TextStyle(color: Brand.close)),
            TextSpan(text: 'Close    '),
            TextSpan(text: '● ', style: TextStyle(color: Brand.off)),
            TextSpan(text: 'Needs a change'),
          ],
        )),
      ]),
    );
  }

  Widget _hintBanner(bool matched) {
    final textColor = matched ? Brand.ink : Colors.white;
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: matched ? Brand.good : Colors.black.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(children: [
          Icon(
            matched ? Icons.check_circle_rounded : Icons.record_voice_over_rounded,
            color: textColor,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(_hint,
                style: TextStyle(
                    color: textColor, fontSize: 17, fontWeight: FontWeight.w700)),
          ),
        ]),
      ),
    );
  }

  Widget? _centerContent() {
    final n = _session.countdownValue;
    if (n != null) {
      return Text('$n',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 130,
            fontWeight: FontWeight.w900,
            shadows: [Shadow(blurRadius: 12, color: Colors.black54)],
          ));
    }
    if (_session.phase == SessionPhase.idle && _camera != null && _error == null) {
      return Container(
        margin: const EdgeInsets.symmetric(horizontal: 12),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.accessibility_new_rounded, color: Colors.white, size: 40),
          const SizedBox(height: 8),
          const Text('Get in position',
              style: TextStyle(
                  color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(
            widget.mode == CaptureMode.smart
                ? 'Stand back so your whole body is visible, then tap Start. You get 3 quick photos and 1 AI photo in 40 seconds.'
                : 'Stand in front of the camera and tap Start. Even a small match to the pose is enough.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white),
          ),
        ]),
      );
    }
    return null;
  }

  Widget _preview(CameraController c) {
    final settings = _app.settings;
    return Center(
      child: AspectRatio(
        aspectRatio: 1 / c.value.aspectRatio,
        child: Stack(fit: StackFit.expand, children: [
          CameraPreview(c),
          if (settings.showSkeleton && _pose != null)
            CustomPaint(
              painter: SkeletonPainter(_pose!, colors: jointColors(_match), mirror: _front),
            ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final camera = _camera;
    final match = _match;
    final score = match?.score ?? 0;
    final matched = match != null &&
        (match.usable || _lenient) &&
        score >= _session.threshold;
    final left = _session.secondsLeft;
    return PopScope(
      // While a session is running, back asks before leaving.
      canPop: !_session.running,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _confirmExit();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(fit: StackFit.expand, children: [
          if (_error != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(_error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white)),
                  const SizedBox(height: 16),
                  FilledButton(onPressed: _openCamera, child: const Text('Retry')),
                ]),
              ),
            )
          else if (camera == null)
            const Center(child: CircularProgressIndicator())
          else
            _preview(camera),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(children: [
                Row(children: [
                  IconButton.filledTonal(
                    tooltip: 'Close',
                    icon: const Icon(Icons.close),
                    onPressed: _confirmExit,
                  ),
                  const Spacer(),
                  IconButton.filledTonal(
                    tooltip: 'Tips',
                    icon: const Icon(Icons.help_outline_rounded),
                    onPressed: _showTips,
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    tooltip: app.settings.voiceEnabled ? 'Mute voice' : 'Turn voice on',
                    icon: Icon(app.settings.voiceEnabled ? Icons.volume_up : Icons.volume_off),
                    onPressed: () => app.update((s) => s.voiceEnabled = !s.voiceEnabled),
                  ),
                ]),
                const SizedBox(height: 8),
                _matchBar(score, matched),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
                  if (left != null)
                    _chip('⏱ ${left ~/ 60}:${(left % 60).toString().padLeft(2, '0')}'),
                  if (_session.isSmart) ...[
                    _chip('Quick photos ${_session.simpleTaken}/${SessionController.simplePhotos}'),
                    _chip(_session.aiTaken ? 'AI photo ✓' : 'AI photo at the end'),
                    _chip('AI today ${app.aiUsedToday}/${SessionController.dailyAiLimit}'),
                  ] else
                    _chip('Photos ${_session.captures} · no limit'),
                  _chip(switch (_session.phase) {
                    SessionPhase.idle => 'Ready',
                    SessionPhase.guiding => _session.isSmart
                        ? 'Guiding you'
                        : (app.settings.autoCapture ? 'Auto capture on' : 'Manual capture'),
                    SessionPhase.adapted => 'Pose adapted 50%',
                    SessionPhase.finished => 'Session complete',
                  }),
                ]),
                Expanded(
                  child: Stack(fit: StackFit.expand, children: [
                    if (app.settings.showOverlay)
                      Align(
                        alignment: Alignment.topRight,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Opacity(
                            opacity: app.settings.overlayOpacity,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: Image.file(app.fileOf(widget.inspiration.file),
                                  width: 96, cacheWidth: 288),
                            ),
                          ),
                        ),
                      ),
                    Center(child: _centerContent()),
                  ]),
                ),
                _hintBanner(matched),
                const SizedBox(height: 12),
                Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                  IconButton.filledTonal(
                    tooltip: 'View photos',
                    icon: Badge(
                      label: Text('${_taken.length}'),
                      isLabelVisible: _taken.isNotEmpty,
                      child: const Icon(Icons.photo_library_rounded),
                    ),
                    onPressed: _taken.isEmpty ? null : _openResults,
                  ),
                  if (_session.phase == SessionPhase.idle ||
                      _session.phase == SessionPhase.finished)
                    FilledButton.icon(
                      onPressed: camera == null ? null : _start,
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: Text(
                          _session.phase == SessionPhase.idle ? 'Start' : 'New session'),
                    )
                  else if (_session.isSmart)
                    _chip('Photos are taken for you')
                  else
                    IconButton.filled(
                      tooltip: 'Take photo',
                      iconSize: 44,
                      icon: const Icon(Icons.camera_rounded),
                      onPressed: camera == null || _session.capturePending ? null : _shutter,
                    ),
                  IconButton.filledTonal(
                    tooltip: 'Switch camera',
                    icon: const Icon(Icons.cameraswitch_rounded),
                    onPressed: camera == null || _session.capturePending
                        ? null
                        : () async {
                      _front = !_front;
                      _pose = null;
                      await _closeCamera();
                      await _openCamera();
                    },
                  ),
                ]),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

class _TipsSheet extends StatelessWidget {
  const _TipsSheet();

  static const _tips = [
    (Icons.stay_current_portrait_rounded, 'Hold the phone upright',
    'Lean it on something steady so it does not move.'),
    (Icons.accessibility_new_rounded, 'Stand back',
    'Take 2 to 3 steps back so your whole body fits in the frame.'),
    (Icons.light_mode_rounded, 'Face the light',
    'Good light helps the app see you. Keep other people out of the picture.'),
    (Icons.traffic_rounded, 'Follow the colors',
    'Green joints are right, yellow are close and red need a change. Listen to the voice tips.'),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Before you start',
                style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            for (final t in _tips)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(t.$1, color: theme.colorScheme.primary),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(t.$2, style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(t.$3),
                    ]),
                  ),
                ]),
              ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Got it'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}