import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../app/theme/scene_tokens.dart';
import '../../data/bridge/scene_bridge.g.dart';

/// Displays a poster/backdrop image with provider headers, falling back to a
/// designed typographic title block (never a broken-image icon or provider name).
class ScenePoster extends StatelessWidget {
  const ScenePoster({
    super.key,
    required this.item,
    this.borderRadius = SceneDimens.radiusPoster,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.topCenter,
    this.showTitleFallback = true,
  });

  final MediaItem item;
  final double borderRadius;
  final BoxFit fit;
  final Alignment alignment;
  final bool showTitleFallback;

  @override
  Widget build(BuildContext context) {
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
              placeholder: (_, __) => Container(color: SceneColors.surface),
              errorWidget: (_, __, ___) => _TitleBlock(
                item: item,
                showTitle: showTitleFallback,
              ),
            )
          : _TitleBlock(item: item, showTitle: showTitleFallback),
    );
  }
}

class _TitleBlock extends StatelessWidget {
  const _TitleBlock({required this.item, required this.showTitle});

  final MediaItem item;
  final bool showTitle;

  String get _typeLabel => switch (item.type) {
        MediaType.movie => 'MOVIE',
        MediaType.tv => 'SERIES',
        MediaType.anime => 'ANIME',
        MediaType.live => 'LIVE',
        MediaType.other => 'TITLE',
      };

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      color: SceneColors.surfaceRaised,
      padding: const EdgeInsets.all(12),
      child: showTitle
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(
                  _typeLabel,
                  style: const TextStyle(
                    color: SceneColors.butter,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  item.title,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: SceneColors.cream,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    height: 1.15,
                  ),
                ),
              ],
            )
          : const SizedBox.shrink(),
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
  if (durationMin != null && durationMin > 0) tokens.add('${durationMin}m');
  if (score != null && score > 0) {
    tokens.add('★ ${score.clamp(0, 10).toStringAsFixed(1)}');
  }
  if (type != null) {
    tokens.add(switch (type) {
      MediaType.movie => 'Movie',
      MediaType.tv => 'Series',
      MediaType.anime => 'Anime',
      MediaType.live => 'Live',
      MediaType.other => 'Title',
    });
  }
  return tokens;
}
