import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/models.dart';
import '../pose/pose_math.dart';
import '../shared/skeleton_painter.dart';
import '../shared/widgets.dart';
import 'mode_screen.dart';
import 'upload_screen.dart';

class GalleryScreen extends StatefulWidget {
  const GalleryScreen({super.key});

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  String _query = '';
  String _filter = 'All';

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final items = app.inspirations.where((i) {
      final matchesFilter = _filter == 'All' ||
          (_filter == 'Favorites' ? i.favorite : i.category == _filter);
      return matchesFilter && i.title.toLowerCase().contains(_query.toLowerCase());
    }).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Inspiration Gallery')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => push(context, const UploadScreen()),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Upload'),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            decoration: const InputDecoration(
                hintText: 'Search poses', prefixIcon: Icon(Icons.search)),
            onChanged: (v) => setState(() => _query = v),
          ),
        ),
        SizedBox(
          height: 56,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              for (final c in ['All', 'Favorites', ...categories])
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    label: Text(c),
                    selected: _filter == c,
                    onSelected: (_) => setState(() => _filter = c),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? const EmptyState(
                  icon: Icons.collections_rounded, message: 'No poses here yet.')
              : GridView.builder(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 90),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 220,
                      childAspectRatio: 0.68,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12),
                  itemCount: items.length,
                  itemBuilder: (context, n) {
                    final i = items[n];
                    return Card(
                      margin: EdgeInsets.zero,
                      child: InkWell(
                        onTap: () => push(context, InspirationScreen(inspiration: i)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: Image.file(app.fileOf(i.file),
                                  fit: BoxFit.cover, cacheWidth: 450),
                            ),
                            ListTile(
                              dense: true,
                              title: Text(i.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                              subtitle: Text(difficultyOf(extractAngles(i.pose))),
                              trailing: i.favorite
                                  ? const Icon(Icons.favorite, size: 18)
                                  : null,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ]),
    );
  }
}

class InspirationScreen extends StatefulWidget {
  const InspirationScreen({super.key, required this.inspiration});
  final Inspiration inspiration;

  @override
  State<InspirationScreen> createState() => _InspirationScreenState();
}

class _InspirationScreenState extends State<InspirationScreen> {
  bool _skeleton = true;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final i = widget.inspiration;
    final angles = extractAngles(i.pose);
    return Scaffold(
      appBar: AppBar(title: Text(i.title), actions: [
        IconButton(
          tooltip: 'Favorite',
          icon: Icon(i.favorite ? Icons.favorite : Icons.favorite_border),
          onPressed: () {
            setState(() => i.favorite = !i.favorite);
            app.saveInspiration(i);
          },
        ),
        IconButton(
          tooltip: 'Delete',
          icon: const Icon(Icons.delete_outline),
          onPressed: () async {
            if (!await confirm(context, 'Delete pose?', 'This cannot be undone.')) return;
            await app.deleteInspiration(i);
            if (context.mounted) Navigator.pop(context);
          },
        ),
      ]),
      body: ListView(padding: const EdgeInsets.all(18), children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: AspectRatio(
              aspectRatio: i.pose.width / i.pose.height,
              child: Stack(fit: StackFit.expand, children: [
                Image.file(app.fileOf(i.file), fit: BoxFit.contain),
                if (_skeleton) CustomPaint(painter: SkeletonPainter(i.pose, contain: true)),
              ]),
            ),
          ),
        ),
        SwitchListTile(
          title: const Text('Show detected landmarks'),
          value: _skeleton,
          onChanged: (v) => setState(() => _skeleton = v),
        ),
        const Text('Category'),
        Wrap(spacing: 8, children: [
          for (final c in categories)
            ChoiceChip(
              label: Text(c),
              selected: i.category == c,
              onSelected: (_) {
                setState(() => i.category = c);
                app.saveInspiration(i);
              },
            ),
        ]),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () => push(context, ModeScreen(inspiration: i)),
          icon: const Icon(Icons.camera_alt_rounded),
          label: const Text('Recreate this pose'),
        ),
        SectionTitle('Joint angles (${difficultyOf(angles)})'),
        for (final e in angles.entries)
          ListTile(
            dense: true,
            title: Text(e.key.label),
            trailing: Text('${e.value.abs().round()}°'),
          ),
      ]),
    );
  }
}
