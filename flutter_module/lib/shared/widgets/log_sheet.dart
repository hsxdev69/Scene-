import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/scene_tokens.dart';
import '../../data/bridge/scene_bridge.g.dart';
import '../../data/catalogue/catalogue_repository.dart';
import 'scene_components.dart';
import 'scene_poster.dart';

class LogSheet extends ConsumerStatefulWidget {
  const LogSheet({super.key, this.initialItem});

  final MediaItem? initialItem;

  @override
  ConsumerState<LogSheet> createState() => _LogSheetState();
}

class _LogSheetState extends ConsumerState<LogSheet> {
  MediaItem? _selected;
  double _rating = 4.0;
  final _reviewCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _selected = widget.initialItem;
  }

  @override
  void dispose() {
    _reviewCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.scene;
    final savedItems = ref.watch(myListProvider).values.toList();
    final item = _selected ?? (savedItems.isNotEmpty ? savedItems.first : null);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          SceneDimens.screenPadding,
          20,
          SceneDimens.screenPadding,
          24 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Log a Film',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 14),
              if (item == null)
                Text(
                  'Open any title and tap + or Log to add it to your watch journal.',
                  style: Theme.of(context).textTheme.bodyMedium,
                )
              else ...[
                Row(
                  children: [
                    SizedBox(
                      width: 52,
                      height: 76,
                      child: ScenePoster(item: item, borderRadius: 8),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Watched today',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(5, (idx) {
                    final starVal = idx + 1.0;
                    final filled = _rating >= starVal;
                    return IconButton(
                      onPressed: () => setState(() => _rating = starVal),
                      icon: Icon(
                        filled ? Icons.star_rounded : Icons.star_border_rounded,
                        color: filled ? p.cinemaRed : p.inkMuted,
                        size: 34,
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _reviewCtrl,
                  style: TextStyle(color: p.ink),
                  maxLines: 2,
                  decoration: InputDecoration(
                    hintText: 'Add a one-line note (optional)…',
                    hintStyle: TextStyle(color: p.inkMuted),
                    filled: true,
                    fillColor: p.paper,
                    border: OutlineInputBorder(
                      borderRadius:
                          BorderRadius.circular(SceneDimens.radiusInput),
                      borderSide: BorderSide(color: p.hairline),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius:
                          BorderRadius.circular(SceneDimens.radiusInput),
                      borderSide: BorderSide(color: p.hairline),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius:
                          BorderRadius.circular(SceneDimens.radiusInput),
                      borderSide: BorderSide(color: p.cinemaRed, width: 1.5),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                PrimaryButton(
                  label: 'Save to Journal',
                  onPressed: () {
                    final entry = JournalEntry(
                      item: item,
                      rating: _rating,
                      review: _reviewCtrl.text.trim(),
                      watchedAt: DateTime.now(),
                    );
                    ref.read(journalProvider.notifier).update((list) => [
                          entry,
                          ...list.where((e) => e.item.id != item.id),
                        ]);
                    ref.read(watchedListProvider.notifier).update((map) {
                      final next = Map<String, MediaItem>.from(map);
                      next[item.id] = item;
                      return next;
                    });
                    Navigator.of(context).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: p.ink,
                        content: Text(
                          'Logged ${item.title} (${_rating.toStringAsFixed(0)}★)',
                          style: TextStyle(color: p.paper),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
