import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:image_picker/image_picker.dart';

import '../core/app_state.dart';
import '../core/models.dart';
import '../services/pose_service.dart';
import '../shared/widgets.dart';
import 'mode_screen.dart';

class UploadScreen extends StatefulWidget {
  const UploadScreen({super.key});

  @override
  State<UploadScreen> createState() => _UploadScreenState();
}

class _UploadScreenState extends State<UploadScreen> {
  static const _tips = [
    'Only one person in the picture',
    'Head, arms and legs clearly visible',
    'Good light and a simple background',
    'Not too far away or cut off',
  ];

  final _boundary = GlobalKey();
  final _zoom = TransformationController();
  final _title = TextEditingController();
  String? _path;
  String _category = categories.first;
  int _turns = 0;
  bool _busy = false;

  @override
  void dispose() {
    _zoom.dispose();
    _title.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    try {
      final file = await ImagePicker()
          .pickImage(source: source, maxWidth: 1600, maxHeight: 1600);
      if (file == null || !mounted) return;
      setState(() {
        _path = file.path;
        _turns = 0;
        _zoom.value = Matrix4.identity();
      });
    } catch (e) {
      if (mounted) showMessage(context, 'Could not open the photo: $e');
    }
  }

  Future<void> _confirm() async {
    setState(() => _busy = true);
    final app = AppScope.read(context);
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    final name = 'insp_$id.png';
    var saved = false;
    try {
      // Save exactly what is framed on screen. Only the inspiration image is
      // cropped; captured photographs are never edited.
      final box = _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await box.toImage(pixelRatio: 1080 / box.size.width);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      await app.storage.writeBytes(name, bytes!.buffer.asUint8List());
      final pose = await detectInPhoto(app.storage.path(name));
      if (pose == null || pose.at(11) == null || pose.at(12) == null) {
        if (mounted) {
          showMessage(context,
              'No clear pose found. Use a photo where one person and both shoulders are visible.');
        }
        return;
      }
      final inspiration = Inspiration(
        id: id,
        file: name,
        title: _title.text.trim().isEmpty ? 'My pose' : _title.text.trim(),
        category: _category,
        pose: pose,
        createdAt: DateTime.now(),
      );
      await app.addInspiration(inspiration);
      saved = true;
      if (mounted) {
        await Navigator.of(context).pushReplacement(MaterialPageRoute(
            builder: (_) => ModeScreen(inspiration: inspiration)));
      }
    } catch (e) {
      if (mounted) showMessage(context, 'Pose analysis failed: $e');
    } finally {
      if (!saved) await app.storage.delete(name);
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _pickerCard(ThemeData theme) => Card(
    child: InkWell(
      onTap: _busy ? null : () => _pick(ImageSource.gallery),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
        child: Column(children: [
          Icon(Icons.add_photo_alternate_rounded,
              size: 64, color: theme.colorScheme.primary),
          const SizedBox(height: 12),
          Text('Tap to choose a photo',
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          const Text(
            'from your gallery, with one person in the pose you want to recreate',
            textAlign: TextAlign.center,
          ),
        ]),
      ),
    ),
  );

  Widget _tipsCard(ThemeData theme) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Tips for a good photo',
            style: theme.textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        for (final tip in _tips)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.check_circle_outline_rounded,
                  size: 20, color: theme.colorScheme.primary),
              const SizedBox(width: 10),
              Expanded(child: Text(tip)),
            ]),
          ),
      ]),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Upload inspiration')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Text('STEP 1 OF 2',
            style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2)),
        const SizedBox(height: 4),
        Text('Choose a pose photo',
            style: theme.textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 16),
        if (_path == null) ...[
          _pickerCard(theme),
          const SizedBox(height: 8),
          _tipsCard(theme),
        ] else ...[
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: AspectRatio(
                aspectRatio: 3 / 4,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: RepaintBoundary(
                    key: _boundary,
                    child: ColoredBox(
                      color: Colors.black,
                      child: InteractiveViewer(
                        transformationController: _zoom,
                        maxScale: 5,
                        child: SizedBox.expand(
                          child: RotatedBox(
                            quarterTurns: _turns,
                            child: Image.file(File(_path!), fit: BoxFit.contain),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Text('Pinch and drag to crop'),
            IconButton(
              tooltip: 'Rotate',
              icon: const Icon(Icons.rotate_90_degrees_cw_rounded),
              onPressed: () => setState(() => _turns = (_turns + 1) % 4),
            ),
          ]),
          TextField(
            controller: _title,
            decoration: const InputDecoration(labelText: 'Name this pose'),
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 8, children: [
            for (final c in categories)
              ChoiceChip(
                label: Text(c),
                selected: _category == c,
                onSelected: (_) => setState(() => _category = c),
              ),
          ]),
        ],
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _busy ? null : () => _pick(ImageSource.gallery),
              icon: const Icon(Icons.photo_rounded),
              label: Text(_path == null ? 'Gallery' : 'Change photo'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _busy ? null : () => _pick(ImageSource.camera),
              icon: const Icon(Icons.photo_camera_rounded),
              label: const Text('Camera'),
            ),
          ),
        ]),
        if (_path != null) ...[
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _busy ? null : _confirm,
            child: Text(_busy ? 'Finding the pose...' : 'Use this pose'),
          ),
        ],
        if (_busy) ...[
          const SizedBox(height: 12),
          const LinearProgressIndicator(),
          const SizedBox(height: 8),
          const Text('Finding the pose in your photo. This takes a few seconds.',
              textAlign: TextAlign.center),
        ],
      ]),
    );
  }
}