import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../app/theme/scene_tokens.dart';
import '../../data/bridge/scene_bridge.g.dart';
import 'scene_components.dart';

/// Displays a poster/backdrop image with provider headers, falling back to a
/// paperRaised tile with serif initial letter (PRD Section 6).
class ScenePoster extends StatelessWidget {
  const ScenePoster({
    super.key,
    required this.item,
    this.borderRadius = SceneDimens.radiusPoster,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.topCenter,
    this.showInitialFallback = true,
  });

  final MediaItem item;
  final double borderRadius;
  final BoxFit fit;
  final Alignment alignment;
  final bool showInitialFallback;

  @override
  Widget build(BuildContext context) {
    final p = context.scene;
    final url = item.posterUrl;
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: url != null && url.isNotEmpty
          ? CachedNetworkImage(
              imageUrl: url,
              httpHeaders: item.posterHeaders,
              fit: fit,
              alignment: alignment,
              width: double.infinity,
              height: double.infinity,
              placeholder: (_, __) => Container(color: p.paperRaised),
              errorWidget: (_, __, ___) => _SerifInitialBlock(
                item: item,
                showInitial: showInitialFallback,
              ),
            )
          : _SerifInitialBlock(
              item: item,
              showInitial: showInitialFallback,
            ),
    );
  }
}

class _SerifInitialBlock extends StatelessWidget {
  const _SerifInitialBlock({required this.item, required this.showInitial});

  final MediaItem item;
  final bool showInitial;

  @override
  Widget build(BuildContext context) {
    final p = context.scene;
    final initial =
        item.title.trim().isNotEmpty ? item.title.trim()[0].toUpperCase() : 'S';
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(
        color: p.paperRaised,
        border: Border.all(color: p.hairline),
      ),
      padding: const EdgeInsets.all(6),
      child: showInitial
          ? LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < 60 || constraints.maxHeight < 80) {
                  return Center(
                    child: Text(
                      initial,
                      style: TextStyle(
                        fontFamily: 'serif',
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: p.cinemaRed,
                      ),
                    ),
                  );
                }
                return Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      initial,
                      style: TextStyle(
                        fontFamily: 'serif',
                        fontSize: 32,
                        fontWeight: FontWeight.w700,
                        color: p.cinemaRed,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.title,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'serif',
                        color: p.ink,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ],
                );
              },
            )
          : const SizedBox.shrink(),
    );
  }
}

/// 2:3 PosterCard matching 02-home.png / 03-browse.png.
class PosterCard extends StatelessWidget {
  const PosterCard({
    super.key,
    required this.item,
    required this.onTap,
    this.rank,
    this.isSaved = false,
    this.onToggleSave,
    this.heroTag,
  });

  final MediaItem item;
  final VoidCallback onTap;
  final int? rank;
  final bool isSaved;
  final VoidCallback? onToggleSave;
  final String? heroTag;

  @override
  Widget build(BuildContext context) {
    final p = context.scene;
    final meta = buildMetaTokens(year: item.year, type: item.type);
    Widget poster = ScenePoster(item: item);
    if (heroTag != null) {
      poster = Hero(tag: heroTag!, child: poster);
    }

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(SceneDimens.radiusPoster),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                if (rank != null)
                  Positioned(
                    left: -4,
                    bottom: -8,
                    child: Stack(
                      children: [
                        Text(
                          '$rank',
                          style: TextStyle(
                            fontFamily: 'serif',
                            fontSize: rank! >= 10 ? 58 : 68,
                            height: 0.9,
                            fontWeight: FontWeight.w900,
                            foreground: Paint()
                              ..style = PaintingStyle.stroke
                              ..strokeWidth = 3
                              ..color = p.cinemaRed,
                          ),
                        ),
                        Text(
                          '$rank',
                          style: TextStyle(
                            fontFamily: 'serif',
                            fontSize: rank! >= 10 ? 58 : 68,
                            height: 0.9,
                            fontWeight: FontWeight.w900,
                            color: p.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                Positioned.fill(
                  left: rank != null ? (rank! >= 10 ? 32 : 24) : 0,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius:
                          BorderRadius.circular(SceneDimens.radiusPoster),
                      boxShadow: const [SceneDimens.warmShadow],
                    ),
                    child: poster,
                  ),
                ),
                if (onToggleSave != null)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: p.paperRaised.withValues(alpha: 0.92),
                        shape: BoxShape.circle,
                        border: Border.all(color: p.hairline),
                      ),
                      alignment: Alignment.center,
                      child: LiquidHeartButton(
                        isFavorite: isSaved,
                        onToggle: onToggleSave!,
                        size: 16,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            item.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'serif',
              color: p.ink,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (meta.isNotEmpty)
            Text(
              meta.join(' • '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 11,
                  ),
            ),
        ],
      ),
    );
  }
}

/// TicketCard for Continue Watching (02-home.png).
class TicketCard extends StatelessWidget {
  const TicketCard({
    super.key,
    required this.item,
    required this.progress,
    required this.subtitle,
    required this.onTap,
  });

  final MediaItem item;
  final double progress;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.scene;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(SceneDimens.radiusCard),
      child: Container(
        width: 224,
        decoration: BoxDecoration(
          color: p.paperRaised,
          borderRadius: BorderRadius.circular(SceneDimens.radiusCard),
          border: Border.all(color: p.hairline),
          boxShadow: const [SceneDimens.warmShadow],
        ),
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                height: 106,
                width: double.infinity,
                child: ScenePoster(item: item, borderRadius: 10),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'serif',
                          color: p.ink,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              fontSize: 11,
                            ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: p.hairline),
                    color: p.paper,
                  ),
                  child: Icon(
                    Icons.play_arrow_rounded,
                    color: p.ink,
                    size: 18,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: progress.clamp(0.05, 1.0),
                minHeight: 3,
                backgroundColor: p.hairline,
                valueColor: AlwaysStoppedAnimation<Color>(p.cinemaRed),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Formats metadata tokens cleanly without "0" or "N/A" spam (PRD Section 7.4).
List<String> buildMetaTokens({
  int? year,
  int? durationMin,
  double? score,
  MediaType? type,
}) {
  final tokens = <String>[];
  if (year != null && year > 1900) tokens.add('$year');
  if (type != null) {
    tokens.add(switch (type) {
      MediaType.movie => 'Movie',
      MediaType.tv => 'Series',
      MediaType.anime => 'Anime',
      MediaType.live => 'Live',
      MediaType.other => 'Film',
    });
  }
  if (durationMin != null && durationMin > 0) {
    final h = durationMin ~/ 60;
    final m = durationMin % 60;
    tokens.add(h > 0 ? '${h}H ${m}M' : '${m}M');
  }
  if (score != null && score > 0) {
    tokens.add('★ ${score.clamp(0, 10).toStringAsFixed(1)}');
  }
  return tokens;
}
