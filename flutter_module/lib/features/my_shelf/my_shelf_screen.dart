import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/scene_tokens.dart';
import '../../data/bridge/scene_bridge.g.dart';
import '../../data/catalogue/catalogue_repository.dart';
import '../../shared/widgets/log_sheet.dart';
import '../../shared/widgets/scene_components.dart';
import '../../shared/widgets/scene_poster.dart';
import '../detail/detail_screen.dart';

class MyShelfScreen extends ConsumerStatefulWidget {
  const MyShelfScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  ConsumerState<MyShelfScreen> createState() => _MyShelfScreenState();
}

class _MyShelfScreenState extends ConsumerState<MyShelfScreen> {
  static const List<String> _tabs = <String>['Saved', 'Watched', 'Journal'];
  late int _tabIndex;

  @override
  void initState() {
    super.initState();
    _tabIndex = widget.initialTab.clamp(0, 2);
  }

  void _openDetail(MediaItem item) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => DetailScreen(item: item)),
    );
  }

  void _openLogSheet() {
    final scene = context.scene;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: scene.paperRaised,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(SceneDimens.radiusSheetTop),
        ),
      ),
      builder: (_) => const LogSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scene = context.scene;
    final savedMap = ref.watch(myListProvider);
    final watchedMap = ref.watch(watchedListProvider);
    final journal = ref.watch(journalProvider);

    final savedItems = savedMap.values.toList();
    final watchedItems = watchedMap.values.toList();

    return Scaffold(
      backgroundColor: scene.paper,
      body: SafeArea(
        child: CustomScrollView(
          slivers: <Widget>[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        if (Navigator.of(context).canPop()) ...<Widget>[
                          IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            onPressed: () => Navigator.of(context).pop(),
                            icon: Icon(Icons.arrow_back_rounded,
                                color: scene.ink),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Text(
                          'My Shelf',
                          style: TextStyle(
                            fontFamily: 'serif',
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            color: scene.ink,
                            letterSpacing: -0.6,
                          ),
                        ),
                        Text(
                          '•',
                          style: TextStyle(
                            fontFamily: 'serif',
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            color: scene.cinemaRed,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 14),
                      decoration: BoxDecoration(
                        color: scene.paperRaised,
                        borderRadius:
                            BorderRadius.circular(SceneDimens.radiusCard),
                        border: Border.all(color: scene.hairline),
                        boxShadow: const [SceneDimens.warmShadow],
                      ),
                      child: Row(
                        children: <Widget>[
                          _ShelfStat(
                            value: '${savedItems.length}',
                            label: 'Saved',
                          ),
                          _StatDivider(color: scene.hairline),
                          _ShelfStat(
                            value: '${watchedItems.length}',
                            label: 'Watched',
                          ),
                          _StatDivider(color: scene.hairline),
                          _ShelfStat(
                            value: '${journal.length}',
                            label: 'Journal',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: List<Widget>.generate(_tabs.length, (i) {
                        return Padding(
                          padding: EdgeInsets.only(right: i < 2 ? 8 : 0),
                          child: SceneChip(
                            label: _tabs[i],
                            selected: _tabIndex == i,
                            onTap: () => setState(() => _tabIndex = i),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 18),
                  ],
                ),
              ),
            ),
            if (_tabIndex == 0)
              _buildVhsGrid(
                items: savedItems,
                emptyTitle: 'Your shelf is empty',
                emptySubtitle:
                    'Tap + on any film or series to save a tape to your shelf.',
              )
            else if (_tabIndex == 1)
              _buildVhsGrid(
                items: watchedItems,
                emptyTitle: 'Nothing watched yet',
                emptySubtitle:
                    'Log a film using the + button to keep track of what you have seen.',
              )
            else if (journal.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: SceneEmptyState(
                    icon: Icons.edit_note_rounded,
                    title: 'No journal entries yet',
                    subtitle: 'Rate a film and jot down a quick memory.',
                    actionLabel: 'Log a film',
                    onAction: _openLogSheet,
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                sliver: SliverList.separated(
                  itemCount: journal.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (_, i) {
                    final entry = journal[i];
                    return InkWell(
                      borderRadius:
                          BorderRadius.circular(SceneDimens.radiusCard),
                      onTap: () => _openDetail(entry.item),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: scene.paperRaised,
                          borderRadius:
                              BorderRadius.circular(SceneDimens.radiusCard),
                          border: Border.all(color: scene.hairline),
                          boxShadow: const [SceneDimens.warmShadow],
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            SizedBox(
                              width: 56,
                              height: 84,
                              child: ScenePoster(
                                item: entry.item,
                                borderRadius: 8,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    entry.item.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'serif',
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: scene.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: List<Widget>.generate(5, (star) {
                                      return Icon(
                                        star < entry.rating
                                            ? Icons.star_rounded
                                            : Icons.star_border_rounded,
                                        size: 16,
                                        color: scene.cinemaRed,
                                      );
                                    }),
                                  ),
                                  if (entry.review.trim().isNotEmpty) ...<Widget>[
                                    const SizedBox(height: 6),
                                    Text(
                                      entry.review,
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13,
                                        height: 1.35,
                                        color: scene.inkMuted,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildVhsGrid({
    required List<MediaItem> items,
    required String emptyTitle,
    required String emptySubtitle,
  }) {
    final scene = context.scene;
    if (items.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: SceneEmptyState(
            icon: Icons.video_library_outlined,
            title: emptyTitle,
            subtitle: emptySubtitle,
          ),
        ),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 16,
          crossAxisSpacing: 14,
          childAspectRatio: 0.62,
        ),
        delegate: SliverChildBuilderDelegate(
          (_, i) {
            final item = items[i];
            final meta = buildMetaTokens(
              year: item.year,
              type: item.type,
              score: item.score,
            ).join(' • ');
            return InkWell(
              borderRadius: BorderRadius.circular(SceneDimens.radiusCard),
              onTap: () => _openDetail(item),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scene.paperRaised,
                  borderRadius: BorderRadius.circular(SceneDimens.radiusCard),
                  border: Border.all(color: scene.hairline),
                  boxShadow: const [SceneDimens.warmShadow],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Stack(
                        children: <Widget>[
                          Positioned.fill(
                            child: ScenePoster(
                              item: item,
                              borderRadius: 8,
                            ),
                          ),
                          Positioned(
                            top: 6,
                            left: 6,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: scene.cinemaRed,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'VHS',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.6,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'serif',
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: scene.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      meta.isNotEmpty ? meta : 'Film',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: scene.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
          childCount: items.length,
        ),
      ),
    );
  }
}

class _ShelfStat extends StatelessWidget {
  const _ShelfStat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scene = context.scene;
    return Expanded(
      child: Column(
        children: <Widget>[
          Text(
            value,
            style: TextStyle(
              fontFamily: 'serif',
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: scene.ink,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: scene.inkMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatDivider extends StatelessWidget {
  const _StatDivider({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 28, color: color);
  }
}
