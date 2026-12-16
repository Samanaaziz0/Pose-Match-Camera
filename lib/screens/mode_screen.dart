import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/models.dart';
import '../pose/session_controller.dart';
import '../shared/widgets.dart';
import 'ai_server_screen.dart';
import 'camera_screen.dart';
import 'train_data_screen.dart';

class ModeScreen extends StatelessWidget {
  const ModeScreen({super.key, required this.inspiration});
  final Inspiration inspiration;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = app.settings;
    final theme = Theme.of(context);
    final used = app.aiUsedToday;
    const limit = SessionController.dailyAiLimit;
    final limited = used >= limit;
    void open(CaptureMode mode) =>
        push(context, CameraScreen(inspiration: inspiration, mode: mode));
    return Scaffold(
      appBar: AppBar(title: const Text('Capture mode'), actions: [
        IconButton(
          tooltip: 'Rate photos (training data)',
          icon: const Icon(Icons.fact_check_outlined),
          onPressed: () => push(context, const TrainDataScreen()),
        ),
        IconButton(
          tooltip: 'AI server',
          icon: const Icon(Icons.cloud_outlined),
          onPressed: () => push(context, const AiServerScreen()),
        ),
      ]),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Text('STEP 2 OF 2',
            style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2)),
        const SizedBox(height: 4),
        Text('Use 40-second AI Smart Capture?',
            style: theme.textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.file(app.fileOf(inspiration.file),
                  width: 48, height: 48, fit: BoxFit.cover, cacheWidth: 144),
            ),
            title: Text(inspiration.title),
            subtitle: const Text('Your target pose'),
          ),
        ),
        if (limited)
          Container(
            margin: const EdgeInsets.symmetric(vertical: 6),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: theme.colorScheme.tertiaryContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.event_available_rounded,
                  color: theme.colorScheme.onTertiaryContainer),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  "You've used all $limit AI photos for today. They reset tomorrow. "
                      'Normal Guided Capture is still available.',
                  style: TextStyle(color: theme.colorScheme.onTertiaryContainer),
                ),
              ),
            ]),
          ),
        const SizedBox(height: 4),
        _ModeOption(
          icon: Icons.auto_awesome_rounded,
          title: 'AI Smart Capture',
          bullets: [
            '40 seconds: 3 quick photos at random moments, then 1 AI photo at the end',
            'If you have not matched ${s.smartThreshold.round()}% by 25 seconds, the guide moves 50% toward your pose',
            'AI photos today: $used of $limit (quick photos do not count)',
          ],
          buttonLabel: limited ? 'AI photos finished for today' : 'Yes, use Smart Capture',
          primary: true,
          onPressed: limited ? null : () => open(CaptureMode.smart),
        ),
        _ModeOption(
          icon: Icons.all_inclusive_rounded,
          title: 'Normal Guided Capture',
          bullets: [
            'Photo is taken when you match ${s.normalThreshold.round()}%',
            'No timer and no photo limit',
            'The pose is never adjusted',
          ],
          buttonLabel: 'No, use Normal Capture',
          primary: false,
          onPressed: () => open(CaptureMode.normal),
        ),
        Card(
          child: SwitchListTile(
            secondary: const Icon(Icons.record_voice_over_rounded),
            title: const Text('Voice guidance'),
            subtitle: const Text('Works in both modes'),
            value: s.voiceEnabled,
            onChanged: (v) => app.update((x) => x.voiceEnabled = v),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
          child: Text('You can change the match percentages in Settings > Capture.',
              style: theme.textTheme.bodySmall),
        ),
      ]),
    );
  }
}

class _ModeOption extends StatelessWidget {
  const _ModeOption({
    required this.icon,
    required this.title,
    required this.bullets,
    required this.buttonLabel,
    required this.primary,
    required this.onPressed,
  });

  final IconData icon;
  final String title;
  final List<String> bullets;
  final String buttonLabel;
  final bool primary;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: scheme.onPrimaryContainer),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(title,
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800)),
            ),
          ]),
          const SizedBox(height: 14),
          for (final b in bullets)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.check_rounded, size: 20, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(child: Text(b)),
              ]),
            ),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: primary
                ? FilledButton(onPressed: onPressed, child: Text(buttonLabel))
                : FilledButton.tonal(onPressed: onPressed, child: Text(buttonLabel)),
          ),
        ]),
      ),
    );
  }
}