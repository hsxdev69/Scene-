import 'package:flutter/material.dart';
import '../../app/theme/scene_tokens.dart';
import '../../data/bridge/scene_bridge.g.dart';
import '../../shared/widgets/scene_poster.dart';
import '../detail/detail_screen.dart';

class BrowseScreen extends StatelessWidget {
  const BrowseScreen({
    super.key,
    required this.sections,
    required this.onRefresh,
  });

  final List<HomeSection> sections;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return RefreshIndicator(
      color: SceneColors.butter,
      backgroundColor: SceneColors.surface,
      onRefresh: onRefresh,
      child: ListView.builder(
        padding: EdgeInsets.only(
          top: MediaQuery.of(context).padding.top + 68,
          bottom: 24,
        ),
        itemCount: sections.length,
        itemBuilder: (ctx, idx) {
          final section = sections[idx];
          if (section.items.isEmpty) return const SizedBox.shrink();

          return Padding(
            padding: const EdgeInsets.only(bottom: SceneDimens.sectionGap),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: SceneDimens.screenPadding,
                  ),
                  child: Text(
                    section.name,
                    style: textTheme.titleLarge,
                  ),
                ),
                const SizedBox(height: SceneDimens.rowGap),
                SizedBox(
                  height: section.horizontalImages ? 148 : 202,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(
                      horizontal: SceneDimens.screenPadding,
                    ),
                    scrollDirection: Axis.horizontal,
                    itemCount: section.items.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 10),
                    itemBuilder: (_, itemIdx) {
                      final item = section.items[itemIdx];
                      return SizedBox(
                        width: section.horizontalImages ? 224 : 120,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(
                            SceneDimens.radiusPoster,
                          ),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => DetailScreen(item: item),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Hero(
                                  tag: 'poster_${item.id}_${section.name}_$itemIdx',
                                  child: ScenePoster(item: item),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodySmall?.copyWith(
                                  color: SceneColors.cream,
                                  fontWeight: FontWeight.w600,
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
          );
        },
      ),
    );
  }
}
