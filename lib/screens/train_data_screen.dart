import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/app_state.dart';
import '../core/models.dart';
import '../pose/judge_features.dart';
import '../pose/pose_math.dart';
import '../services/label_store.dart';
import '../shared/widgets.dart';

class TrainDataScreen extends StatefulWidget {
  const TrainDataScreen({super.key});

  @override
  State<TrainDataScreen> createState() => _TrainDataScreenState();
}

class _TrainDataScreenState extends State<TrainDataScreen> {
  Map<String, int> _labels = {};
  bool _loaded = false;
  final _skipped = <String>{};

  @override
  void initState() {
    super.initState();
    LabelStore.load().then((v) {
      if (!mounted) return;
      setState(() {
        _labels = v;
        _loaded = true;
      });
    });
  }

  // AI-edited photos are excluded: their angles describe the real shot.
  bool _rateable(AppState app, Photo p) =>
      !p.id.endsWith('_ai') &&
          p.target.isNotEmpty &&
          p.user.isNotEmpty &&
          app.inspiration(p.inspirationId) != null;

  Future<void> _rate(Photo p, int label) async {
    _labels[p.id] = label;
    await LabelStore.save(_labels);
    if (mounted) setState(() {});
  }

  Future<void> _export(AppState app) async {
    final b = StringBuffer();
    b.writeln([
      for (final f in Feature.values) ...['${f.name}_diff', '${f.name}_vis', '${f.name}_dist'],
      'label',
      'rule_score',
      'mode',
      'photo_id',
    ].join(','));
    var n = 0;
    for (final p in app.photos) {
      final label = _labels[p.id];
      if (label == null || !_rateable(app, p)) continue;
      final x = judgeFeatures(p.target, p.user);
      b.writeln([
        ...x.map((v) => v.toStringAsFixed(4)),
        label,
        p.score.toStringAsFixed(1),
        p.mode.name,
        p.id,
      ].join(','));
      n++;
    }
    if (n == 0) {
      showMessage(context, 'Rate some photos first.');
      return;
    }
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/pose_labels.csv');
    await file.writeAsString(b.toString());
    await SharePlus.instance.share(ShareParams(files: [XFile(file.path)]));
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final theme = Theme.of(context);
    final rateable = app.photos.where((p) => _rateable(app, p)).toList();
    final todo = rateable
        .where((p) => !_labels.containsKey(p.id) && !_skipped.contains(p.id))
        .toList();
    final yes = rateable.where((p) => _labels[p.id] == 1).length;
    final no = rateable.where((p) => _labels[p.id] == 0).length;

    Widget body;
    if (!_loaded) {
      body = const Center(child: CircularProgressIndicator());
    } else if (todo.isEmpty) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            'No photos left to rate.\nTake more photos with different poses, '
                'or tap the share icon to export your answers.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge,
          ),
        ),
      );
    } else {
      final p = todo.first;
      final insp = app.inspiration(p.inspirationId)!;
      Widget pic(String label, File f) => Expanded(
        child: Column(children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.file(f, fit: BoxFit.contain, cacheWidth: 700),
            ),
          ),
        ]),
      );
      body = Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          Text('Rated ${yes + no}   ·   Match $yes   ·   Not a match $no',
              style: theme.textTheme.labelLarge),
          const SizedBox(height: 12),
          Expanded(
            child: Row(children: [
              pic('Inspiration', app.fileOf(insp.file)),
              const SizedBox(width: 12),
              pic('Your photo', app.fileOf(p.file)),
            ]),
          ),
          const SizedBox(height: 12),
          Text('Does the pose in your photo match the inspiration?',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('Say Yes only if the arms, legs and body direction look the same.',
              textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: FilledButton.tonal(
                onPressed: () => _rate(p, 0),
                child: const Text('No'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: () => _rate(p, 1),
                child: const Text('Yes, it matches'),
              ),
            ),
          ]),
          TextButton(
            onPressed: () => setState(() => _skipped.add(p.id)),
            child: const Text('Skip this one'),
          ),
        ]),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Rate photos'), actions: [
        IconButton(
          tooltip: 'Export your answers',
          icon: const Icon(Icons.ios_share_rounded),
          onPressed: () => _export(app),
        ),
      ]),
      body: body,
    );
  }
}