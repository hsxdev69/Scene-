import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/scene_tokens.dart';
import '../../data/bridge/scene_bridge.g.dart';
import '../../data/catalogue/catalogue_repository.dart';
import '../../shared/widgets/scene_poster.dart';
import '../detail/detail_screen.dart';

class StageScreen extends ConsumerStatefulWidget {
  const StageScreen({
    super.key,
    required this.sections,
    required this.onRefresh,
  });

  final List<HomeSection> sections;
  final Future<void> Function() onRefresh;

  @override
  ConsumerState<StageScreen> createState() => _StageScreenState();
}

class _StageScreenState extends ConsumerState<StageScreen> {
  final PageController _pageController = PageController();
  int _currentIndex = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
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
    final excluded = ref.watch(stageExcludedProvider);
    final myList = ref.watch(myListProvider);
    final queue = ref.read(catalogueRepositoryProvider).buildStageQueue(
          widget.sections,
          excludedIds: excluded,
        );

    if (queue.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(SceneDimens.screenPadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.movie_filter_rounded,
                size: 48,
                color: SceneColors.butter,
              ),
              const SizedBox(height: 12),
              Text(
                'No titles in Stage right now.',
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: widget.onRefresh,
                child: const Text('Refresh Catalogue'),
              ),
            ],
          ),
        ),
      );
    }

    final safeIndex = _currentIndex.clamp(0, queue.length - 1);

    return Stack(
      children: [
        PageView.builder(
          controller: _pageController,
          scrollDirection: Axis.vertical,
          itemCount: queue.length,
          onPageChanged: (i) => setState(() => _currentIndex = i),
          itemBuilder: (ctx, idx) {
            final item = queue[idx];
            final inList = myList.containsKey(item.id);
            final meta = buildMetaTokens(
              year: item.year,
              score: item.score,
              type: item.type,
            );

            return GestureDetector(
              onLongPress: () {
                showModalBottomSheet<void>(
                  context: context,
                  backgroundColor: SceneColors.surface,
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(SceneDimens.radiusSheetTop),
                    ),
                  ),
                  builder: (sheetCtx) => SafeArea(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ListTile(
                          leading: const Icon(
                            Icons.info_outline_rounded,
                            color: SceneColors.cream,
                          ),
                          title: const Text(
                            'View Details',
                            style: TextStyle(color: SceneColors.cream),
                          ),
                          onTap: () {
                            Navigator.pop(sheetCtx);
                            _openDetail(item);
                          },
                        ),
                        ListTile(
                          leading: const Icon(
                            Icons.visibility_off_rounded,
                            color: SceneColors.coral,
                          ),
                          title: const Text(
                            'Not interested',
                            style: TextStyle(color: SceneColors.cream),
                          ),
                          onTap: () {
                            Navigator.pop(sheetCtx);
                            ref.read(stageExcludedProvider.notifier).update(
                                  (s) => {...s, item.id},
                                );
                          },
                        ),
                      ],
                    ),
                  ),
                );
              },
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ScenePoster(
                    item: item,
                    borderRadius: 0,
                    fit: BoxFit.cover,
                    showTitleFallback: false,
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.0, 0.45, 0.8, 1.0],
                        colors: [
                          Color(0x9914100C),
                          Color(0x1A14100C),
                          Color(0xCC14100C),
                          Color(0xF214100C),
                        ],
                      ),
                    ),
                  ),
                  // Right action rail
                  Positioned(
                    right: 14,
                    bottom: 130,
                    child: Column(
                      children: [
                        _RailButton(
                          icon: inList
                              ? Icons.bookmark_added_rounded
                              : Icons.bookmark_add_outlined,
                          label: inList ? 'Saved' : 'My List',
                          color: inList ? SceneColors.butter : SceneColors.cream,
                          onTap: () {
                            ref.read(myListProvider.notifier).update((map) {
                              final next = Map<String, MediaItem>.from(map);
                              if (inList) {
                                next.remove(item.id);
                              } else {
                                next[item.id] = item;
                              }
                              return next;
                            });
                          },
                        ),
                        const SizedBox(height: 18),
                        _RailButton(
                          icon: Icons.info_outline_rounded,
                          label: 'Info',
                          color: SceneColors.cream,
                          onTap: () => _openDetail(item),
                        ),
                      ],
                    ),
                  ),
                  // Bottom thumb zone: Title + Meta + Primary Play CTA
                  Positioned(
                    left: SceneDimens.screenPadding,
                    right: 78,
                    bottom: 24,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (meta.isNotEmpty) ...[
                          Text(
                            meta.join(' · '),
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(
                                  color: SceneColors.butter,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                          const SizedBox(height: 6),
                        ],
                        Text(
                          item.title.toUpperCase(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context)
                              .textTheme
                              .displayLarge
                              ?.copyWith(fontSize: 36),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: () =>
                                    _openDetail(item, autoPlay: true),
                                icon: const Icon(Icons.play_arrow_rounded),
                                label: const Text('Play'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            SizedBox(
                              width: 56,
                              height: 52,
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                  backgroundColor: const Color(0x661E1812),
                                ),
                                onPressed: () => _openDetail(item),
                                child: const Icon(
                                  Icons.chevron_right_rounded,
                                  color: SceneColors.cream,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        // Top progress segments
        Positioned(
          top: MediaQuery.of(context).padding.top + 62,
          left: SceneDimens.screenPadding,
          right: SceneDimens.screenPadding,
          child: Row(
            children: List.generate(queue.length, (idx) {
              final active = idx == safeIndex;
              return Expanded(
                child: Container(
                  height: 3,
                  margin: EdgeInsets.only(
                    right: idx == queue.length - 1 ? 0 : 4,
                  ),
                  decoration: BoxDecoration(
                    color: active
                        ? SceneColors.butter
                        : const Color(0x4DF5EBDD),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              );
            }),
          ),
        ),
      ],
    );
  }
}

class _RailButton extends StatelessWidget {
  const _RailButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
              color: Color(0x8814100C),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              color: SceneColors.cream,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
