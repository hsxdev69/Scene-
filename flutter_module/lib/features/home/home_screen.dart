import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/scene_tokens.dart';
import '../../data/bridge/scene_bridge.g.dart';
import '../../data/catalogue/catalogue_repository.dart';
import '../../shared/widgets/scene_components.dart';
import '../../shared/widgets/scene_poster.dart';
import '../../shared/widgets/vhs_shelf.dart';
import '../detail/detail_screen.dart';
import '../search/search_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({
    super.key,
    required this.sections,
    required this.onRefresh,
    required this.onOpenProfile,
  });

  final List<HomeSection> sections;
  final Future<void> Function() onRefresh;
  final VoidCallback onOpenProfile;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  static const List<String> _categories = <String>[
    'For You',
    'Movies',
    'Series',
    'Anime',
  ];

  MediaItem? _activeCenterItem;
  String _selectedCategory = 'For You';

  bool _matchesCategory(MediaItem item) {
    return switch (_selectedCategory) {
      'Movies' => item.type == MediaType.movie || item.type == MediaType.other,
      'Series' => item.type == MediaType.tv,
      'Anime' => item.type == MediaType.anime,
      _ => true,
    };
  }

  void _openDetail(MediaItem item, {bool autoPlay = false}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DetailScreen(item: item, autoTriggerPlay: autoPlay),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.scene;
    final repo = ref.read(catalogueRepositoryProvider);
    final excluded = ref.watch(stageExcludedProvider);
    final myList = ref.watch(myListProvider);
    final continueList = ref.watch(continueWatchingProvider);
    final avatar = panFlixAvatarById(ref.watch(selectedAvatarIdProvider));

    final filteredSections = _selectedCategory == 'For You'
        ? widget.sections
        : widget.sections
            .map(
              (s) => HomeSection(
                providerId: s.providerId,
                name: s.name,
                items: s.items.where(_matchesCategory).toList(),
                horizontalImages: s.horizontalImages,
              ),
            )
            .where((s) => s.items.isNotEmpty)
            .toList();

    final displaySections =
        filteredSections.isNotEmpty ? filteredSections : widget.sections;

    final shelfItems = repo.buildStageQueue(
      displaySections,
      excludedIds: excluded,
      limit: 8,
    );
    final centerItem = _activeCenterItem != null &&
            shelfItems.any((e) => e.id == _activeCenterItem!.id)
        ? _activeCenterItem!
        : (shelfItems.isNotEmpty ? shelfItems.first : null);

    final trendingItems = displaySections.isNotEmpty
        ? displaySections.first.items.take(10).toList()
        : <MediaItem>[];

    return RefreshIndicator(
      color: p.cinemaRed,
      backgroundColor: p.paperRaised,
      onRefresh: widget.onRefresh,
      child: CustomScrollView(
        slivers: [
          // Header: PanFlix• + Search + Avatar
          SliverToBoxAdapter(
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  SceneDimens.screenPadding,
                  10,
                  SceneDimens.screenPadding,
                  10,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const SceneWordmark(),
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: p.paperGlass,
                            shape: BoxShape.circle,
                            border: Border.all(color: p.hairline),
                          ),
                          child: IconButton(
                            padding: EdgeInsets.zero,
                            icon: Icon(Icons.search_rounded, color: p.ink),
                            onPressed: () => Navigator.of(context).push(
                              buildSearchExpandRoute(
                                context: context,
                                sections: widget.sections,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        GestureDetector(
                          onTap: widget.onOpenProfile,
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: p.paperRaised,
                              shape: BoxShape.circle,
                              border: Border.all(color: p.cinemaRed, width: 1.6),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Image.asset(
                              avatar.assetPath,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Apple TV-style quick category shortcuts
          SliverToBoxAdapter(
            child: SizedBox(
              height: 46,
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(
                  SceneDimens.screenPadding,
                  2,
                  SceneDimens.screenPadding,
                  10,
                ),
                scrollDirection: Axis.horizontal,
                itemCount: _categories.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, idx) {
                  final cat = _categories[idx];
                  final selected = _selectedCategory == cat;
                  return SceneChip(
                    label: cat,
                    selected: selected,
                    onTap: () => setState(() => _selectedCategory = cat),
                  );
                },
              ),
            ),
          ),

          // Featured Shelf Hero
          if (shelfItems.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: VhsShelf(
                items: shelfItems,
                onCenterChanged: (item) =>
                    setState(() => _activeCenterItem = item),
                onTapItem: (item) => _openDetail(item),
              ),
            ),
            if (centerItem != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    SceneDimens.screenPadding,
                    12,
                    SceneDimens.screenPadding,
                    24,
                  ),
                  child: Column(
                    children: [
                      Text(
                        centerItem.title,
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.displayMedium,
                      ),
                      const SizedBox(height: 8),
                      Builder(
                        builder: (_) {
                          final meta = buildMetaTokens(
                            year: centerItem.year,
                            type: centerItem.type,
                          );
                          return Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              for (final token in meta)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: p.paperGlass,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(color: p.hairline),
                                  ),
                                  child: Text(
                                    token.toUpperCase(),
                                    style: TextStyle(
                                      color: p.inkMuted,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.1,
                                    ),
                                  ),
                                ),
                              if (centerItem.score != null &&
                                  centerItem.score! > 0)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: p.cinemaRed.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: p.cinemaRed.withValues(alpha: 0.4),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.star_rounded,
                                        color: p.cinemaRed,
                                        size: 13,
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        centerItem.score!.toStringAsFixed(1),
                                        style: TextStyle(
                                          color: p.ink,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 156,
                            height: 48,
                            child: PrimaryButton(
                              label: 'Play',
                              icon: Icons.play_arrow_rounded,
                              onPressed: () =>
                                  _openDetail(centerItem, autoPlay: true),
                            ),
                          ),
                          const SizedBox(width: 10),
                          _CircleAction(
                            icon: myList.containsKey(centerItem.id)
                                ? Icons.check_rounded
                                : Icons.add_rounded,
                            active: myList.containsKey(centerItem.id),
                            onTap: () {
                              ref.read(myListProvider.notifier).update((map) {
                                final next = Map<String, MediaItem>.from(map);
                                if (next.containsKey(centerItem.id)) {
                                  next.remove(centerItem.id);
                                } else {
                                  next[centerItem.id] = centerItem;
                                }
                                return next;
                              });
                            },
                          ),
                          const SizedBox(width: 10),
                          _CircleAction(
                            icon: Icons.info_outline_rounded,
                            onTap: () => _openDetail(centerItem),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],

          // Continue Watching (only shown if progress exists)
          if (continueList.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: SectionHeader(title: 'Continue Watching'),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 190,
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(
                    SceneDimens.screenPadding,
                    10,
                    SceneDimens.screenPadding,
                    18,
                  ),
                  scrollDirection: Axis.horizontal,
                  itemCount: continueList.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (_, idx) {
                    final cw = continueList[idx];
                    return TicketCard(
                      item: cw.item,
                      progress: cw.progress,
                      subtitle: cw.remainingLabel,
                      onTap: () => _openDetail(cw.item, autoPlay: true),
                    );
                  },
                ),
              ),
            ),
          ],

          // Trending Tonight with Rank Badges
          if (trendingItems.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: SectionHeader(title: 'Trending Tonight'),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 224,
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(
                    SceneDimens.screenPadding,
                    10,
                    SceneDimens.screenPadding,
                    22,
                  ),
                  scrollDirection: Axis.horizontal,
                  itemCount: trendingItems.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (_, idx) {
                    final item = trendingItems[idx];
                    return SizedBox(
                      width: 118,
                      child: PosterCard(
                        item: item,
                        rank: idx + 1,
                        heroTag: 'home_trend_${item.id}_$idx',
                        onTap: () => _openDetail(item),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],

          // Remaining provider sections
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (ctx, idx) {
                final sectionIndex = idx + 1;
                if (sectionIndex >= displaySections.length) return null;
                final section = displaySections[sectionIndex];
                if (section.items.isEmpty) return const SizedBox.shrink();

                return Padding(
                  padding:
                      const EdgeInsets.only(bottom: SceneDimens.sectionGap),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SectionHeader(title: section.name),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 214,
                        child: ListView.separated(
                          padding: const EdgeInsets.symmetric(
                            horizontal: SceneDimens.screenPadding,
                          ),
                          scrollDirection: Axis.horizontal,
                          itemCount: section.items.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 12),
                          itemBuilder: (_, itemIdx) {
                            final item = section.items[itemIdx];
                            return SceneSkeletonReveal(
                              index: itemIdx,
                              child: SizedBox(
                                width: 118,
                                child: PosterCard(
                                  item: item,
                                  isSaved: myList.containsKey(item.id),
                                  onToggleSave: () {
                                    ref
                                        .read(myListProvider.notifier)
                                        .update((map) {
                                      final next =
                                          Map<String, MediaItem>.from(map);
                                      if (next.containsKey(item.id)) {
                                        next.remove(item.id);
                                      } else {
                                        next[item.id] = item;
                                      }
                                      return next;
                                    });
                                  },
                                  onTap: () => _openDetail(item),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                );
              },
              childCount: displaySections.length > 1
                  ? displaySections.length - 1
                  : 0,
            ),
          ),
        ],
      ),
    );
  }
}

class _CircleAction extends StatelessWidget {
  const _CircleAction({
    required this.icon,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final p = context.scene;
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: active ? p.cinemaRed.withValues(alpha: 0.14) : p.paperGlass,
          shape: BoxShape.circle,
          border: Border.all(
            color: active ? p.cinemaRed : p.hairline,
          ),
        ),
        child: Icon(
          icon,
          color: active ? p.cinemaRed : p.ink,
          size: 22,
        ),
      ),
    );
  }
}
