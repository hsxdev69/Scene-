import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/scene_tokens.dart';
import '../../data/bridge/bridge_error.dart';
import '../../data/bridge/scene_bridge.g.dart';
import '../../data/bridge/scene_bridge_client.dart';
import '../../data/catalogue/catalogue_repository.dart';
import '../../shared/widgets/log_sheet.dart';
import '../../shared/widgets/scene_components.dart';
import '../../shared/widgets/scene_poster.dart';
import '../person/person_screen.dart';

class DetailScreen extends ConsumerStatefulWidget {
  const DetailScreen({
    super.key,
    required this.item,
    this.autoTriggerPlay = false,
  });

  final MediaItem item;
  final bool autoTriggerPlay;

  @override
  ConsumerState<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends ConsumerState<DetailScreen> {
  MediaDetail? _detail;
  bool _loading = true;
  bool _plotExpanded = false;
  int _selectedSeasonIndex = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadDetail();
  }

  Future<void> _loadDetail() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final detail = await ref
          .read(catalogueRepositoryProvider)
          .loadDetail(widget.item.id);
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _loading = false;
      });
      if (widget.autoTriggerPlay) {
        final firstEpId = detail.seasons.isNotEmpty &&
                detail.seasons.first.episodes.isNotEmpty
            ? detail.seasons.first.episodes.first.id
            : null;
        _openSourcePicker(episodeId: firstEpId);
      }
    } on BridgeError catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.humanMessage;
        _loading = false;
      });
    }
  }

  Future<void> _openSourcePicker({String? episodeId}) async {
    final bridge = ref.read(sceneBridgeClientProvider);
    final item = _detail?.item ?? widget.item;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.scene.paperRaised,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(SceneDimens.radiusSheetTop),
        ),
      ),
      builder: (_) => _SourcePickerSheet(
        mediaId: widget.item.id,
        episodeId: episodeId,
        title: item.title,
        bridge: bridge,
        onPlaybackDone: (result) {
          if (result.durationMs > 0) {
            ref.read(continueWatchingProvider.notifier).update((list) {
              final entry = ContinueWatchingEntry(
                item: item,
                positionMs: result.positionMs,
                durationMs: result.durationMs,
                episodeId: result.episodeId,
              );
              return [
                entry,
                ...list.where((e) => e.item.id != item.id),
              ];
            });
          }
          if (result.completed) {
            ref.read(watchedListProvider.notifier).update((map) {
              final next = Map<String, MediaItem>.from(map);
              next[item.id] = item;
              return next;
            });
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.scene;
    final textTheme = Theme.of(context).textTheme;
    final detail = _detail;
    final item = detail?.item ?? widget.item;
    final inList = ref.watch(myListProvider).containsKey(item.id);
    final backdropUrl = detail?.backdropUrl?.isNotEmpty == true
        ? detail!.backdropUrl!
        : item.posterUrl;

    final meta = buildMetaTokens(
      year: item.year,
      durationMin: detail?.durationMin,
      type: item.type,
    );

    return Scaffold(
      backgroundColor: p.paper,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // 16:9 Backdrop
                SizedBox(
                  height: 270,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (backdropUrl != null && backdropUrl.isNotEmpty)
                        CachedNetworkImage(
                          imageUrl: backdropUrl,
                          httpHeaders: item.posterHeaders,
                          fit: BoxFit.cover,
                          alignment: Alignment.topCenter,
                          errorWidget: (_, __, ___) =>
                              ScenePoster(item: item, showInitialFallback: false),
                        )
                      else
                        ScenePoster(item: item, showInitialFallback: false),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: const [0.0, 0.55, 1.0],
                            colors: [
                              const Color(0x3317130E),
                              Colors.transparent,
                              p.paper,
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Top Back + Bookmark Bar
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: SceneDimens.screenPadding,
                      vertical: 8,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _TopIconCircle(
                          icon: Icons.arrow_back_ios_new_rounded,
                          onTap: () => Navigator.of(context).pop(),
                        ),
                        _TopIconCircle(
                          icon: inList
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_border_rounded,
                          iconColor: inList ? p.cinemaRed : p.ink,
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
                      ],
                    ),
                  ),
                ),

                // Overlapping VHS Cover + Title + Play block
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    SceneDimens.screenPadding,
                    188,
                    SceneDimens.screenPadding,
                    0,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Transform.rotate(
                        angle: -0.052, // -3° VHS sleeve tilt
                        child: Container(
                          width: 112,
                          height: 164,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: const [SceneDimens.warmShadow],
                          ),
                          child: ScenePoster(item: item, borderRadius: 10),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.displayMedium,
                            ),
                            if (meta.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                meta.join(' • ').toUpperCase(),
                                style: textTheme.labelSmall?.copyWith(
                                  letterSpacing: 1.4,
                                ),
                              ),
                            ],
                            if (item.score != null && item.score! > 0 ||
                                detail?.contentRating != null) ...[
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  if (item.score != null && item.score! > 0) ...[
                                    Icon(
                                      Icons.star_rounded,
                                      color: p.cinemaRed,
                                      size: 16,
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      item.score!.toStringAsFixed(1),
                                      style: TextStyle(
                                        color: p.ink,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                  ],
                                  if (detail?.contentRating != null &&
                                      detail!.contentRating!.isNotEmpty)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        border: Border.all(color: p.hairline),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        detail.contentRating!,
                                        style: TextStyle(
                                          color: p.inkMuted,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Action Row + Synopsis + Cast + Episodes + Recommendations
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                SceneDimens.screenPadding,
                20,
                SceneDimens.screenPadding,
                36,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: PrimaryButton(
                          label: 'Play',
                          icon: Icons.play_arrow_rounded,
                          onPressed: _loading
                              ? null
                              : () {
                                  final firstEpId = detail != null &&
                                          detail.seasons.isNotEmpty &&
                                          detail.seasons.first.episodes
                                              .isNotEmpty
                                      ? detail.seasons.first.episodes.first.id
                                      : null;
                                  _openSourcePicker(episodeId: firstEpId);
                                },
                        ),
                      ),
                      const SizedBox(width: 10),
                      _LabeledCircleBtn(
                        icon: inList ? Icons.check_rounded : Icons.add_rounded,
                        label: 'My List',
                        active: inList,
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
                      const SizedBox(width: 10),
                      _LabeledCircleBtn(
                        icon: Icons.star_border_rounded,
                        label: 'Log',
                        onTap: () => showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: p.paperRaised,
                          shape: const RoundedRectangleBorder(
                            borderRadius: BorderRadius.vertical(
                              top: Radius.circular(SceneDimens.radiusSheetTop),
                            ),
                          ),
                          builder: (_) => LogSheet(initialItem: item),
                        ),
                      ),
                    ],
                  ),
                  if (_loading) ...[
                    const SizedBox(height: 28),
                    const SkeletonBox(width: double.infinity, height: 74),
                    const SizedBox(height: 16),
                    const SkeletonBox(width: 220, height: 22),
                  ] else if (_error != null) ...[
                    const SizedBox(height: 20),
                    Text(
                      _error!,
                      style: textTheme.bodyMedium?.copyWith(color: p.cinemaRed),
                    ),
                    const SizedBox(height: 12),
                    SceneOutlineButton(
                      label: 'Retry',
                      onPressed: _loadDetail,
                    ),
                  ] else if (detail != null) ...[
                    if (detail.plot != null && detail.plot!.isNotEmpty) ...[
                      const SizedBox(height: 22),
                      GestureDetector(
                        onTap: () =>
                            setState(() => _plotExpanded = !_plotExpanded),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              detail.plot!,
                              maxLines: _plotExpanded ? null : 4,
                              overflow: _plotExpanded
                                  ? TextOverflow.visible
                                  : TextOverflow.ellipsis,
                              style: textTheme.bodyLarge,
                            ),
                            if (!_plotExpanded)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  'more',
                                  style: TextStyle(
                                    color: p.cinemaRed,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                    if (detail.tags.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: detail.tags
                            .take(6)
                            .map(
                              (tag) => Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: p.paperRaised,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(color: p.hairline),
                                ),
                                child: Text(
                                  tag,
                                  style: TextStyle(
                                    color: p.ink,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                    if (detail.actors.isNotEmpty) ...[
                      const SizedBox(height: 28),
                      Text('Cast', style: textTheme.titleLarge),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 112,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: detail.actors.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 14),
                          itemBuilder: (_, idx) {
                            final actor = detail.actors[idx];
                            final initial = actor.name.isNotEmpty
                                ? actor.name[0].toUpperCase()
                                : '?';
                            return GestureDetector(
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => PersonScreen(actor: actor),
                                ),
                              ),
                              child: SizedBox(
                                width: 72,
                                child: Column(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(2),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(color: p.hairline),
                                      ),
                                      child: CircleAvatar(
                                        radius: 28,
                                        backgroundColor: p.paperRaised,
                                        backgroundImage: actor.imageUrl !=
                                                    null &&
                                                actor.imageUrl!.isNotEmpty
                                            ? CachedNetworkImageProvider(
                                                actor.imageUrl!,
                                              )
                                            : null,
                                        child: (actor.imageUrl == null ||
                                                actor.imageUrl!.isEmpty)
                                            ? Text(
                                                initial,
                                                style: TextStyle(
                                                  fontFamily: 'serif',
                                                  color: p.cinemaRed,
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 18,
                                                ),
                                              )
                                            : null,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      actor.name,
                                      maxLines: 2,
                                      textAlign: TextAlign.center,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: p.ink,
                                        fontSize: 11,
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
                    if (detail.seasons.isNotEmpty) ...[
                      const SizedBox(height: 28),
                      Text('Episodes', style: textTheme.titleLarge),
                      if (detail.seasons.length > 1) ...[
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 40,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: detail.seasons.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 8),
                            itemBuilder: (_, idx) {
                              final season = detail.seasons[idx];
                              return SceneChip(
                                label: 'Season ${season.number}',
                                selected: idx == _selectedSeasonIndex,
                                onTap: () =>
                                    setState(() => _selectedSeasonIndex = idx),
                              );
                            },
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      ...detail.seasons[_selectedSeasonIndex
                              .clamp(0, detail.seasons.length - 1)]
                          .episodes
                          .map((ep) {
                        final epNum = ep.number;
                        final epTitle = ep.title?.isNotEmpty == true
                            ? ep.title!
                            : 'Episode ${epNum ?? ""}';
                        return InkWell(
                          onTap: () => _openSourcePicker(episodeId: ep.id),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: p.paperRaised,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: p.hairline),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: p.paper,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: p.hairline),
                                  ),
                                  child: Text(
                                    '${epNum ?? "•"}',
                                    style: TextStyle(
                                      fontFamily: 'serif',
                                      color: p.cinemaRed,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        epTitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily: 'serif',
                                          color: p.ink,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 15,
                                        ),
                                      ),
                                      if (ep.runtimeMin != null &&
                                          ep.runtimeMin! > 0)
                                        Text(
                                          '${ep.runtimeMin}m',
                                          style: textTheme.bodySmall,
                                        ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  Icons.play_circle_filled_rounded,
                                  color: p.cinemaRed,
                                  size: 28,
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ],
                    if (detail.recommendations.isNotEmpty) ...[
                      const SizedBox(height: 28),
                      Text('More Like This', style: textTheme.titleLarge),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 214,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: detail.recommendations.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 12),
                          itemBuilder: (_, idx) {
                            final rec = detail.recommendations[idx];
                            return SizedBox(
                              width: 118,
                              child: PosterCard(
                                item: rec,
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => DetailScreen(item: rec),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TopIconCircle extends StatelessWidget {
  const _TopIconCircle({
    required this.icon,
    required this.onTap,
    this.iconColor,
  });

  final IconData icon;
  final VoidCallback onTap;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final p = context.scene;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: p.paperRaised.withValues(alpha: 0.9),
          shape: BoxShape.circle,
          border: Border.all(color: p.hairline),
        ),
        child: Icon(icon, color: iconColor ?? p.ink, size: 19),
      ),
    );
  }
}

class _LabeledCircleBtn extends StatelessWidget {
  const _LabeledCircleBtn({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final p = context.scene;
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: p.paperRaised,
              shape: BoxShape.circle,
              border: Border.all(color: active ? p.cinemaRed : p.hairline),
            ),
            child: Icon(icon, color: active ? p.cinemaRed : p.ink, size: 22),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(color: p.inkMuted, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _SourcePickerSheet extends StatefulWidget {
  const _SourcePickerSheet({
    required this.mediaId,
    required this.episodeId,
    required this.title,
    required this.bridge,
    required this.onPlaybackDone,
  });

  final String mediaId;
  final String? episodeId;
  final String title;
  final SceneBridgeClient bridge;
  final ValueChanged<PlaybackResult> onPlaybackDone;

  @override
  State<_SourcePickerSheet> createState() => _SourcePickerSheetState();
}

class _SourcePickerSheetState extends State<_SourcePickerSheet> {
  List<StreamSource>? _sources;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final sources = await widget.bridge.loadSources(
        widget.mediaId,
        episodeId: widget.episodeId,
      );
      if (!mounted) return;
      setState(() {
        _sources = sources;
        _loading = false;
      });
    } on BridgeError catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.humanMessage;
        _loading = false;
      });
    }
  }

  Future<void> _play(StreamSource source) async {
    try {
      final result = await widget.bridge.play(
        widget.mediaId,
        episodeId: widget.episodeId,
        sourceId: source.id,
      );
      widget.onPlaybackDone(result);
      if (mounted) Navigator.of(context).pop();
    } on BridgeError catch (e) {
      if (!mounted) return;
      setState(() => _error = e.humanMessage);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.scene;
    final textTheme = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          SceneDimens.screenPadding,
          20,
          SceneDimens.screenPadding,
          24,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Select Stream', style: textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(widget.title, style: textTheme.bodySmall),
              const SizedBox(height: 14),
              if (_loading)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Center(
                    child: CircularProgressIndicator(color: p.cinemaRed),
                  ),
                )
              else if (_error != null) ...[
                Text(
                  _error!,
                  style: textTheme.bodyMedium?.copyWith(color: p.cinemaRed),
                ),
                const SizedBox(height: 14),
                SceneOutlineButton(label: 'Retry', onPressed: _fetch),
              ] else if (_sources != null) ...[
                ..._sources!.map(
                  (s) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: p.paper,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: p.hairline),
                      ),
                      child: ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        title: Text(
                          s.name,
                          style: TextStyle(
                            color: p.ink,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: s.quality != null
                            ? Text(s.quality!, style: textTheme.bodySmall)
                            : null,
                        trailing: Icon(
                          Icons.play_arrow_rounded,
                          color: p.cinemaRed,
                        ),
                        onTap: () => _play(s),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
