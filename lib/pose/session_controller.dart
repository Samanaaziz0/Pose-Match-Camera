import 'dart:math' as math;

enum CaptureMode {
  smart('AI Smart Capture'),
  normal('Normal Guided Capture');

  const CaptureMode(this.label);
  final String label;
}

enum SessionPhase { idle, guiding, adapted, finished }

enum EventType { say, countdown, capture, simple, ai, adapt, finished }

class SessionEvent {
  const SessionEvent(this.type, {this.text = '', this.number = 0});
  final EventType type;
  final String text;
  final int number;
}

/// All timing and capture rules for both modes. No Flutter code, so it is
/// fully unit-testable.
///
/// Smart mode: 40 seconds, 3 quick photos at random moments, then 1 AI photo
/// at the end. Normal mode: no timer, no photo limit.
class SessionController {
  SessionController({
    required this.mode,
    required this.threshold,
    this.countdownSeconds = 3,
    this.autoCapture = true,
    List<double>? simpleTimes,
  }) : simpleTimes = simpleTimes ?? _randomTimes();

  static const double sessionSeconds = 40;
  static const double adaptAt = 25;
  static const double waitForUser = 10;
  static const double holdSeconds = 1;
  static const int simplePhotos = 3;
  static const int dailyAiLimit = 12;

  /// Three random moments, spaced apart, all well before the final countdown.
  static List<double> _randomTimes() {
    final r = math.Random();
    return [for (var i = 0; i < simplePhotos; i++) 4.0 + i * 7 + r.nextDouble() * 4];
  }

  final CaptureMode mode;
  final double threshold;
  final int countdownSeconds;
  final bool autoCapture;
  final List<double> simpleTimes;

  SessionPhase phase = SessionPhase.idle;
  int captures = 0;
  int simpleTaken = 0;
  bool aiTaken = false;
  bool capturePending = false;
  bool everMatched = false;
  bool adapted = false;

  double _elapsed = 0;
  double _held = 0;
  double _cooldown = 0;
  double? _countdown;
  int _lastNumber = 0;
  int _nextSimple = 0;
  int _aiFailures = 0;
  bool _announced10 = false;

  bool get isSmart => mode == CaptureMode.smart;
  bool get running => phase == SessionPhase.guiding || phase == SessionPhase.adapted;
  double get elapsed => _elapsed;
  int? get countdownValue => _countdown == null ? null : _countdown!.ceil();

  /// Seconds left in a smart session, or null in normal mode.
  int? get secondsLeft {
    if (!isSmart) return null;
    final left = sessionSeconds - _elapsed;
    return left < 0 ? 0 : left.ceil();
  }

  List<SessionEvent> start() {
    phase = SessionPhase.guiding;
    return [
      SessionEvent(EventType.say,
          text: isSmart
              ? 'Smart capture started. You have forty seconds. Three quick photos, then one final photo.'
              : 'Guided capture started. Take your time.'),
    ];
  }

  /// Advances the session. [score] is null when the body is not clearly visible.
  List<SessionEvent> advance(double dt, double? score) {
    if (!running || capturePending) return const [];
    final events = <SessionEvent>[];
    _elapsed += dt;
    if (score != null && score >= threshold) everMatched = true;
    if (isSmart) {
      _advanceSmart(dt, score, events);
    } else {
      _advanceNormal(dt, score, events);
    }
    return events;
  }

  void _advanceNormal(double dt, double? score, List<SessionEvent> events) {
    if (_cooldown > 0) _cooldown -= dt;
    if (_countdown != null) {
      // The countdown is cancelled if the pose is clearly lost.
      if (score == null || score < threshold - 10) {
        _countdown = null;
        _held = 0;
        events.add(const SessionEvent(EventType.say, text: 'Pose lost. Try again.'));
      } else {
        _tickCountdown(dt, EventType.capture, events);
        return;
      }
    }
    final matched = score != null && score >= threshold;
    _held = matched ? _held + dt : 0;
    if (autoCapture && _cooldown <= 0 && _held >= holdSeconds - 0.001) {
      _held = 0;
      _startCountdown(events, 'Hold your position.');
    }
  }

  void _advanceSmart(double dt, double? score, List<SessionEvent> events) {
    final finalStart = sessionSeconds - countdownSeconds;

    // Final countdown in progress.
    if (_countdown != null) {
      if (score == null) {
        _countdown = null;
        events.add(const SessionEvent(EventType.say,
            text: 'I lost you. Step back into the frame.'));
      } else {
        _tickCountdown(dt, EventType.ai, events);
        return;
      }
    }

    if (!_announced10 && sessionSeconds - _elapsed <= 10) {
      _announced10 = true;
      events.add(const SessionEvent(EventType.say, text: 'Ten seconds left.'));
    }

    // If the exact pose was never reached, move the guide 50% toward the user.
    if (!adapted && !everMatched && _elapsed >= adaptAt) {
      adapted = true;
      phase = SessionPhase.adapted;
      events.add(const SessionEvent(EventType.adapt,
          text: 'I have adjusted the pose to suit you. Follow the new guide.'));
    }

    // Quick photos: no pose check, only taken while the person is visible.
    if (score != null &&
        _elapsed < finalStart &&
        _nextSimple < simpleTimes.length &&
        _elapsed >= simpleTimes[_nextSimple]) {
      _nextSimple++;
      capturePending = true;
      events.add(const SessionEvent(EventType.simple));
      return;
    }

    // The AI photo at the end. Waits (up to 10 s) if nobody is in view.
    if (_elapsed >= finalStart) {
      if (score != null) {
        _startCountdown(events, 'Final photo. Hold your best pose.');
      } else if (_elapsed >= sessionSeconds + waitForUser) {
        _finish(events, 'I could not see you clearly. Please start a new session.');
      }
    }
  }

  void _startCountdown(List<SessionEvent> events, String message) {
    _countdown = countdownSeconds.toDouble();
    _lastNumber = countdownSeconds;
    events.add(SessionEvent(EventType.say, text: message));
    events.add(SessionEvent(EventType.countdown, number: countdownSeconds));
  }

  void _tickCountdown(double dt, EventType captureType, List<SessionEvent> events) {
    _countdown = _countdown! - dt;
    if (_countdown! <= 0.001) {
      _countdown = null;
      capturePending = true;
      events.add(SessionEvent(captureType));
    } else if (_countdown!.ceil() < _lastNumber) {
      _lastNumber = _countdown!.ceil();
      events.add(SessionEvent(EventType.countdown, number: _lastNumber));
    }
  }

  /// Manual shutter (normal mode only). Returns false when not allowed.
  bool requestManualCapture() {
    if (isSmart || capturePending || phase == SessionPhase.finished) return false;
    _countdown = null;
    capturePending = true;
    return true;
  }

  List<SessionEvent> captureSucceeded({bool ai = false}) {
    capturePending = false;
    captures++;
    final events = <SessionEvent>[];
    if (isSmart) {
      if (ai) {
        aiTaken = true;
        _finish(events, 'Session complete. Your AI photo is saved.');
      } else {
        simpleTaken++;
      }
    } else {
      _cooldown = 8;
      _held = 0;
      events.add(const SessionEvent(EventType.say, text: 'Photo captured.'));
    }
    return events;
  }

  List<SessionEvent> captureFailed({bool ai = false}) {
    capturePending = false;
    _held = 0;
    final events = <SessionEvent>[];
    if (isSmart && ai) {
      // The countdown restarts by itself; give up after three failures.
      _aiFailures++;
      if (_aiFailures >= 3) {
        _finish(events, 'I could not save the final photo. Please try again.');
      }
    } else if (!isSmart) {
      _cooldown = 3;
    }
    return events;
  }

  void _finish(List<SessionEvent> events, String message) {
    phase = SessionPhase.finished;
    events.add(SessionEvent(EventType.finished, text: message));
  }
}