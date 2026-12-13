import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/app_state.dart';
import '../pose/pose_math.dart';
import '../shared/widgets.dart';
import 'photo_screens.dart';
import 'start_screens.dart';

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.icon, required this.children});
  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Row(children: [
              Icon(icon, color: theme.colorScheme.primary),
              const SizedBox(width: 10),
              Text(title,
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800)),
            ]),
          ),
          ...children,
        ]),
      ),
    );
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = app.settings;
    Widget toggle(String title, String? subtitle, bool value, ValueChanged<bool> onChanged) =>
        SwitchListTile(
          title: Text(title),
          subtitle: subtitle == null ? null : Text(subtitle),
          value: value,
          onChanged: onChanged,
        );
    Widget slider(String title, double value, double min, double max,
        ValueChanged<double> onChanged, {int? divisions}) =>
        ListTile(
          title: Text(title),
          subtitle: Slider(
              value: value.clamp(min, max).toDouble(),
              min: min,
              max: max,
              divisions: divisions,
              onChanged: onChanged),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        _Group(title: 'Voice', icon: Icons.record_voice_over_rounded, children: [
          toggle('Voice guidance', 'Spoken tips while you pose. On by default.',
              s.voiceEnabled, (v) => app.update((x) => x.voiceEnabled = v)),
          slider('Volume ${(s.voiceVolume * 100).round()}%', s.voiceVolume, 0, 1,
                  (v) => app.update((x) => x.voiceVolume = v)),
          slider('Speaking speed', s.voiceRate, 0.3, 0.7,
                  (v) => app.update((x) => x.voiceRate = v)),
          ListTile(
            leading: const Icon(Icons.play_arrow_rounded),
            title: const Text('Test voice'),
            enabled: s.voiceEnabled,
            onTap: () => app.voice.say('Raise your right arm slightly.', important: true),
          ),
        ]),
        _Group(title: 'Camera', icon: Icons.camera_alt_rounded, children: [
          toggle('Start with front camera', null, s.frontCamera,
                  (v) => app.update((x) => x.frontCamera = v)),
          toggle('Higher photo quality', 'Uses more memory and may slow older phones.',
              s.highQuality, (v) => app.update((x) => x.highQuality = v)),
          toggle('Show skeleton', 'Colored joints over the live camera.', s.showSkeleton,
                  (v) => app.update((x) => x.showSkeleton = v)),
          toggle('Show inspiration photo', 'A small copy in the corner of the camera.',
              s.showOverlay, (v) => app.update((x) => x.showOverlay = v)),
          slider('Inspiration photo opacity', s.overlayOpacity, 0.2, 1,
                  (v) => app.update((x) => x.overlayOpacity = v)),
          toggle('Mirror the inspiration pose', 'Swap left and right in the target pose.',
              s.mirrorPose, (v) => app.update((x) => x.mirrorPose = v)),
        ]),
        _Group(title: 'Capture', icon: Icons.timer_rounded, children: [
          toggle('Automatic capture', 'Takes the photo when you hold a matching pose.',
              s.autoCapture, (v) => app.update((x) => x.autoCapture = v)),
          const ListTile(title: Text('Countdown before capture')),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<int>(
              expandedInsets: EdgeInsets.zero,
              segments: const [
                ButtonSegment(value: 3, label: Text('3 s')),
                ButtonSegment(value: 5, label: Text('5 s')),
                ButtonSegment(value: 10, label: Text('10 s')),
              ],
              selected: {s.countdown},
              onSelectionChanged: (v) => app.update((x) => x.countdown = v.first),
            ),
          ),
          slider('Normal mode match: ${s.normalThreshold.round()}%', s.normalThreshold, 60,
              90, (v) => app.update((x) => x.normalThreshold = v), divisions: 30),
          slider('Smart mode match: ${s.smartThreshold.round()}%', s.smartThreshold, 80, 85,
                  (v) => app.update((x) => x.smartThreshold = v), divisions: 5),
          slider('Matching strictness: ${s.strictness.label}',
              (2 - s.strictness.index).toDouble(), 0, 2,
                  (v) => app.update((x) => x.strictness = Strictness.values[2 - v.round()]),
              divisions: 2),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text('Strictness: left is flexible, right is strict.'),
          ),
        ]),
        _Group(title: 'Appearance', icon: Icons.palette_rounded, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: SegmentedButton<int>(
              expandedInsets: EdgeInsets.zero,
              segments: const [
                ButtonSegment(value: 0, label: Text('System')),
                ButtonSegment(value: 1, label: Text('Light')),
                ButtonSegment(value: 2, label: Text('Dark')),
              ],
              selected: {s.theme},
              onSelectionChanged: (v) => app.update((x) => x.theme = v.first),
            ),
          ),
        ]),
        Card(
          child: ListTile(
            leading: const Icon(Icons.privacy_tip_rounded),
            title: const Text('Privacy and permissions'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => push(context, const PrivacyScreen()),
          ),
        ),
      ]),
    );
  }
}

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final signedIn = app.cloud.user != null;
    Widget info(IconData icon, String title, String body) => Card(
      child: ListTile(leading: Icon(icon), title: Text(title), subtitle: Text(body)),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy and permissions')),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        info(Icons.camera_alt_rounded, 'Camera',
            'Asked when you first open the camera. Frames are analysed on this phone and are not uploaded.'),
        info(Icons.photo_rounded, 'Photo access',
            'The system picker shares only the photo you choose. Saving to your gallery may ask for permission.'),
        info(Icons.mic_off_rounded, 'Microphone', 'Not used and not requested.'),
        info(Icons.face_rounded, 'Your appearance',
            'Photos are stored as the camera took them. No filters, makeup or background changes.'),
        Card(
          child: SwitchListTile(
            title: const Text('Cloud backup'),
            subtitle: Text(signedIn
                ? 'Uploads new inspiration photos, captures and history to your account.'
                : 'Sign in to enable backup.'),
            value: app.settings.cloudBackup && signedIn,
            onChanged: signedIn ? (v) => app.update((s) => s.cloudBackup = v) : null,
          ),
        ),
        if (app.syncError != null)
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text('Last backup problem: ${app.syncError}'),
          ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error),
          icon: const Icon(Icons.delete_forever_rounded),
          label: const Text('Delete all my data'),
          onPressed: () async {
            if (!await confirm(context, 'Delete everything?',
                'All photos, poses and history on this phone${signedIn ? ' and in your cloud account' : ''} will be removed.')) {
              return;
            }
            try {
              await app.deleteAllData();
              if (context.mounted) showMessage(context, 'Your data was deleted.');
            } catch (e) {
              if (context.mounted) showMessage(context, 'Could not delete: $e');
            }
          },
        ),
      ]),
    );
  }
}

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _pickAvatar(BuildContext context) async {
    final app = AppScope.read(context);
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 512);
    if (file == null) return;
    final old = app.settings.avatarFile;
    final name = await app.storage
        .importFile(file.path, 'avatar_${DateTime.now().millisecondsSinceEpoch}.jpg');
    await app.update((s) => s.avatarFile = name);
    if (old.isNotEmpty) await app.storage.delete(old);
  }

  Future<void> _rename(BuildContext context) async {
    final app = AppScope.read(context);
    final controller = TextEditingController(text: app.settings.displayName);
    final name = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Your name'),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          FilledButton(
              onPressed: () => Navigator.pop(c, controller.text.trim()),
              child: const Text('Save')),
        ],
      ),
    );
    if (name != null) await app.update((s) => s.displayName = name);
  }

  Future<void> _account(BuildContext context) async {
    final app = AppScope.read(context);
    await app.cloud.signOut();
    await app.update((s) {
      s.guest = false;
      s.cloudBackup = false;
    });
    if (!context.mounted) return;
    await Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const AuthScreen()), (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final user = app.cloud.user;
    final name = app.settings.displayName.isNotEmpty
        ? app.settings.displayName
        : (user?.displayName ?? 'Guest');
    var best = 0.0;
    for (final p in app.photos) {
      if (p.score > best) best = p.score;
    }
    Widget stat(String label, String value) => Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 18),
          child: Column(children: [
            Text(value, style: Theme.of(context).textTheme.headlineSmall),
            Text(label),
          ]),
        ),
      ),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Profile'), actions: [
        IconButton(
          tooltip: 'Settings',
          icon: const Icon(Icons.settings_rounded),
          onPressed: () => push(context, const SettingsScreen()),
        ),
      ]),
      body: ListView(padding: const EdgeInsets.all(18), children: [
        Center(
          child: Semantics(
            button: true,
            label: 'Change profile picture',
            child: GestureDetector(
              onTap: () => _pickAvatar(context),
              child: CircleAvatar(
                radius: 52,
                backgroundImage: app.settings.avatarFile.isEmpty
                    ? null
                    : FileImage(app.fileOf(app.settings.avatarFile)),
                child: app.settings.avatarFile.isEmpty
                    ? const Icon(Icons.add_a_photo_rounded, size: 34)
                    : null,
              ),
            ),
          ),
        ),
        TextButton.icon(
          onPressed: () => _rename(context),
          icon: const Icon(Icons.edit, size: 18),
          label: Text(name),
        ),
        Center(child: Text(user?.email ?? 'Guest account')),
        const SizedBox(height: 12),
        if (user == null)
          Card(
            child: ListTile(
              leading: const Icon(Icons.cloud_off_rounded),
              title: const Text('You are using a guest account'),
              subtitle: const Text(
                  'Your data stays on this phone. Sign in to back up your poses and photos.'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => _account(context),
            ),
          ),
        Row(children: [
          stat('Photos', '${app.photos.length}'),
          stat('Sessions', '${app.sessions.length}'),
          stat('Best', '${best.round()}%'),
        ]),
        Card(
          child: ListTile(
            leading: const Icon(Icons.history_rounded),
            title: const Text('Saved sessions'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => push(context, const HistoryScreen()),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.help_outline_rounded),
            title: const Text('Help and tutorials'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => push(context, const HelpScreen()),
          ),
        ),
        Card(
          child: ListTile(
            leading: Icon(user == null ? Icons.login : Icons.logout),
            title: Text(user == null ? 'Sign in' : 'Sign out'),
            onTap: () => _account(context),
          ),
        ),
      ]),
    );
  }
}

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  static const _topics = {
    'How to use the app':
    'Tap Start Pose Matching, choose an inspiration photo, answer the Smart Capture question, then tap Start on the camera screen.',
    'Choosing an inspiration photo':
    'Use one person, good light, and arms and legs clearly visible. Crop out other people.',
    'Positioning the camera':
    'Stand the phone upright and still at about waist to chest height. Step back until your whole pose is visible.',
    'How pose adaptation works':
    'A Smart Capture session lasts 40 seconds. You get 3 quick photos at random moments and 1 AI photo at the end. If you have not matched your target by 25 seconds, each visible joint target moves halfway toward your best pose: adjusted = target + 0.5 x (yours - target). Only the guide changes, never your photo. You can take 12 AI photos per day; quick photos do not count.',
    'Limits':
    'Matching is an estimate from a 2D image. It cannot judge depth well, such as turning sideways or moving a leg toward the camera. Do not force an uncomfortable position.',
  };

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Help and tutorials')),
    body: ListView(padding: const EdgeInsets.all(14), children: [
      for (final e in _topics.entries)
        Card(
          child: ExpansionTile(
            title: Text(e.key),
            shape: const Border(),
            collapsedShape: const Border(),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: [Text(e.value)],
          ),
        ),
      const SectionTitle('Need a refresher?'),
      Card(
        child: Column(children: [
          ListTile(
            leading: const Icon(Icons.slideshow_rounded),
            title: const Text('Replay the welcome tour'),
            onTap: () => push(context, const OnboardingScreen()),
          ),
          ListTile(
            leading: const Icon(Icons.tips_and_updates_rounded),
            title: const Text('Show camera tips again'),
            onTap: () async {
              final prefs = await SharedPreferences.getInstance();
              await prefs.remove('camera_tips_seen');
              if (context.mounted) {
                showMessage(context,
                    'The tips will show the next time you open the camera.');
              }
            },
          ),
        ]),
      ),
    ]),
  );
}