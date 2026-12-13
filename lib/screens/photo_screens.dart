import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:share_plus/share_plus.dart';

import '../core/app_state.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../pose/guidance.dart';
import '../pose/pose_math.dart';
import '../shared/widgets.dart';
import 'camera_screen.dart';
import 'upload_screen.dart';

Widget _photoGrid(AppState app, List<Photo> photos, void Function(Photo) onTap) =>
    GridView.builder(
      padding: const EdgeInsets.all(14),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 170,
          childAspectRatio: 0.75,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10),
      itemCount: photos.length,
      itemBuilder: (context, i) {
        final p = photos[i];
        return Semantics(
          button: true,
          label: 'Photo, ${p.score.round()} percent match',
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => onTap(p),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(fit: StackFit.expand, children: [
                Image.file(app.fileOf(p.file), fit: BoxFit.cover, cacheWidth: 360),
                Positioned(
                  left: 8,
                  bottom: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: p.quick ? Colors.white70 : (p.fullMatch ? Brand.good : Brand.close),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(p.quick ? 'Quick' : (p.ai ? 'AI ${p.score.round()}%' : '${p.score.round()}%'),
                        style: const TextStyle(
                            color: Brand.ink,
                            fontWeight: FontWeight.w800,
                            fontSize: 12)),
                  ),
                ),
                if (p.favorite)
                  const Positioned(
                    right: 8,
                    top: 8,
                    child: Icon(Icons.favorite,
                        color: Colors.white,
                        shadows: [Shadow(blurRadius: 6, color: Colors.black54)]),
                  ),
              ]),
            ),
          ),
        );
      },
    );

class SavedPhotosScreen extends StatefulWidget {
  const SavedPhotosScreen({super.key});

  @override
  State<SavedPhotosScreen> createState() => _SavedPhotosScreenState();
}

class _SavedPhotosScreenState extends State<SavedPhotosScreen> {
  String _filter = 'All';

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final albums = {for (final p in app.photos) if (p.album.isNotEmpty) p.album};
    final filters = ['All', 'Favorites', ...albums];
    if (!filters.contains(_filter)) _filter = 'All';
    final photos = app.photos
        .where((p) =>
    _filter == 'All' || (_filter == 'Favorites' ? p.favorite : p.album == _filter))
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Saved Photos'), actions: [
        IconButton(
          tooltip: 'Capture history',
          icon: const Icon(Icons.history_rounded),
          onPressed: () => push(context, const HistoryScreen()),
        ),
      ]),
      body: app.photos.isEmpty
          ? EmptyState(
        icon: Icons.photo_library_rounded,
        message: 'No photos yet. Your captured photos will appear here.',
        action: FilledButton.icon(
          onPressed: () => push(context, const UploadScreen()),
          icon: const Icon(Icons.camera_alt_rounded),
          label: const Text('Start Pose Matching'),
        ),
      )
          : Column(children: [
        SizedBox(
          height: 56,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              for (final f in filters)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    label: Text(f),
                    selected: _filter == f,
                    onSelected: (_) => setState(() => _filter = f),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: photos.isEmpty
              ? const EmptyState(
              icon: Icons.folder_open_rounded,
              message: 'No photos in this album or filter.')
              : _photoGrid(app, photos,
                  (p) => push(context, PhotoPreviewScreen(photo: p))),
        ),
      ]),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) => Expanded(
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: color),
          const SizedBox(height: 4),
          Text(label, style: TextStyle(fontSize: 12, color: color)),
        ]),
      ),
    ),
  );
}

class PhotoPreviewScreen extends StatefulWidget {
  const PhotoPreviewScreen({super.key, required this.photo});
  final Photo photo;

  @override
  State<PhotoPreviewScreen> createState() => _PhotoPreviewScreenState();
}

class _PhotoPreviewScreenState extends State<PhotoPreviewScreen> {
  Future<void> _save(AppState app) async {
    try {
      if (!await Gal.hasAccess(toAlbum: true)) {
        await Gal.requestAccess(toAlbum: true);
      }
      await Gal.putImage(app.storage.path(widget.photo.file), album: 'PoseMatch');
      if (mounted) showMessage(context, 'Saved to your phone gallery.');
    } catch (e) {
      if (mounted) showMessage(context, 'Could not save: $e');
    }
  }

  Future<void> _share(AppState app) async {
    try {
      await SharePlus.instance
          .share(ShareParams(files: [XFile(app.storage.path(widget.photo.file))]));
    } catch (e) {
      if (mounted) showMessage(context, 'Could not share: $e');
    }
  }

  Future<void> _album(AppState app) async {
    final controller = TextEditingController(text: widget.photo.album);
    final name = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Album name'),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(c, controller.text.trim()),
              child: const Text('Save')),
        ],
      ),
    );
    if (name == null) return;
    widget.photo.album = name;
    await app.savePhoto(widget.photo);
  }

  Future<void> _retake(AppState app) async {
    final p = widget.photo;
    final inspiration = app.inspiration(p.inspirationId);
    if (inspiration == null) {
      showMessage(context, 'The inspiration photo was deleted.');
      return;
    }
    if (!await confirm(context, 'Retake?', 'This photo will be deleted.')) return;
    await app.deletePhoto(p);
    if (!mounted) return;
    // Close any camera screen underneath before opening a new one.
    final navigator = Navigator.of(context);
    navigator.popUntil((route) => route.isFirst);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    await navigator.push(MaterialPageRoute(
        builder: (_) => CameraScreen(inspiration: inspiration, mode: p.mode)));
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final theme = Theme.of(context);
    final p = widget.photo;
    if (!app.photos.contains(p)) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyState(
            icon: Icons.delete_outline, message: 'This photo was deleted.'),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(p.quick ? 'Quick photo' : (p.ai ? 'AI photo · ${p.score.round()}% match' : 'Match ${p.score.round()}%')), actions: [
        IconButton(
          tooltip: 'Favorite',
          icon: Icon(p.favorite ? Icons.favorite : Icons.favorite_border),
          onPressed: () {
            setState(() => p.favorite = !p.favorite);
            app.savePhoto(p);
          },
        ),
        IconButton(
          tooltip: 'Pose analysis',
          icon: const Icon(Icons.insights_rounded),
          onPressed: () => push(context, AnalysisScreen(photo: p)),
        ),
      ]),
      body: Column(children: [
        Expanded(child: InteractiveViewer(child: Image.file(app.fileOf(p.file)))),
        if (!p.fullMatch && !p.quick)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(14, 8, 14, 0),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.tertiaryContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(children: [
              Icon(Icons.info_outline_rounded,
                  color: theme.colorScheme.onTertiaryContainer),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Closest pose: the match target was not reached for this photo.',
                  style: TextStyle(color: theme.colorScheme.onTertiaryContainer),
                ),
              ),
            ]),
          ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
            child: Row(children: [
              _ActionButton(
                  icon: Icons.replay_rounded, label: 'Retake', onTap: () => _retake(app)),
              _ActionButton(
                  icon: Icons.download_rounded, label: 'Save', onTap: () => _save(app)),
              _ActionButton(
                  icon: Icons.share_rounded, label: 'Share', onTap: () => _share(app)),
              _ActionButton(
                  icon: Icons.folder_rounded, label: 'Album', onTap: () => _album(app)),
              _ActionButton(
                icon: Icons.delete_rounded,
                label: 'Delete',
                color: theme.colorScheme.error,
                onTap: () async {
                  if (!await confirm(context, 'Delete photo?', 'This cannot be undone.')) {
                    return;
                  }
                  await app.deletePhoto(p);
                  if (context.mounted) Navigator.pop(context);
                },
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

class ResultsScreen extends StatelessWidget {
  const ResultsScreen({super.key, required this.photos, required this.inspiration});
  final List<Photo> photos;
  final Inspiration? inspiration;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final visible = photos.where(app.photos.contains).toList();
    var best = 0.0;
    for (final p in visible) {
      if (p.score > best) best = p.score;
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Photo Results')),
      body: Column(children: [
        if (inspiration != null)
          Card(
            margin: const EdgeInsets.fromLTRB(14, 8, 14, 0),
            child: ListTile(
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.file(app.fileOf(inspiration!.file),
                    width: 48, height: 48, fit: BoxFit.cover, cacheWidth: 144),
              ),
              title: Text('Inspiration: ${inspiration!.title}'),
              subtitle: Text('${visible.length} photos · best match ${best.round()}%'),
            ),
          ),
        Expanded(
          child: visible.isEmpty
              ? const EmptyState(
              icon: Icons.photo_library_rounded, message: 'No photos here.')
              : _photoGrid(
              app, visible, (p) => push(context, PhotoPreviewScreen(photo: p))),
        ),
      ]),
    );
  }
}

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Capture history')),
      body: app.sessions.isEmpty
          ? const EmptyState(icon: Icons.history_rounded, message: 'No sessions yet.')
          : ListView(padding: const EdgeInsets.all(14), children: [
        for (final s in app.sessions)
          Card(
            child: ListTile(
              title: Text(s.mode.label),
              subtitle: Text(
                  '${s.startedAt.toString().substring(0, 16)}\n'
                      '${s.captures} photos · best ${s.bestScore.round()}%'
                      '${s.adapted ? ' · adapted' : ''}'),
              isThreeLine: true,
              trailing: const Icon(Icons.chevron_right),
              onTap: () => push(
                context,
                ResultsScreen(
                  photos: app.photos.where((p) => p.sessionId == s.id).toList(),
                  inspiration: app.inspiration(s.inspirationId),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

class AnalysisScreen extends StatelessWidget {
  const AnalysisScreen({super.key, required this.photo});
  final Photo photo;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final inspiration = app.inspiration(photo.inspirationId);
    final match = comparePose(photo.target, photo.user, strictness: app.settings.strictness);
    return Scaffold(
      appBar: AppBar(title: const Text('Pose analysis')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        SizedBox(
          height: 220,
          child: Row(children: [
            if (inspiration != null)
              Expanded(child: Image.file(app.fileOf(inspiration.file))),
            const SizedBox(width: 8),
            Expanded(child: Image.file(app.fileOf(photo.file))),
          ]),
        ),
        const SizedBox(height: 4),
        const Card(
          child: Padding(
            padding: EdgeInsets.all(14),
            child: Text(
                'How to read this: green means the joint matches the inspiration, yellow is close and red needs a change. '
                    'The numbers are angles (target / yours).'),
          ),
        ),
        SectionTitle('Score at capture: ${photo.score.round()}%'),
        for (final r in match.features)
          Card(
            child: ListTile(
              leading: Icon(Icons.circle,
                  color: switch (r.status) {
                    JointStatus.good => Brand.good,
                    JointStatus.close => Brand.close,
                    JointStatus.off => Brand.off,
                    JointStatus.hidden => Colors.grey,
                  }),
              title: Text(r.feature.label),
              subtitle: Text(switch (r.status) {
                JointStatus.good => 'Looks good',
                JointStatus.hidden => 'Not clearly visible',
                _ => instructionFor(r),
              }),
              trailing: Text(
                  '${r.target.abs().round()}° / ${r.user == null ? '–' : '${r.user!.abs().round()}°'}'),
            ),
          ),
        const Padding(
          padding: EdgeInsets.all(8),
          child: Text('Angles are estimated from a flat 2D photo, so treat them as a guide.'),
        ),
      ]),
    );
  }
}