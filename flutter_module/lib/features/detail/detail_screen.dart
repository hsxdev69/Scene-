import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/scene_tokens.dart';
import '../../data/bridge/bridge_error.dart';
import '../../data/bridge/scene_bridge.g.dart';
import '../../data/bridge/scene_bridge_client.dart';
import '../../data/catalogue/catalogue_repository.dart';
import '../../data/downloads/download_repository.dart';
import '../../shared/widgets/log_sheet.dart';
import '../../shared/widgets/scene_blob_loading.dart';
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

  bool _resolvingPlay = false;
  final GlobalKey _sourcesBtnKey = GlobalKey();
  final GlobalKey _logBtnKey = GlobalKey();

  void _recordPlaybackResult(MediaItem item, PlaybackResult result) {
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
  }

  Future<void> _playWithPreferredLanguage({String? episodeId}) async {
    if (_resolvingPlay) return;
    setState(() => _resolvingPlay = true);
    final bridge = ref.read(sceneBridgeClientProvider);
    final item = _detail?.item ?? widget.item;
    final perTitleLang = ref.read(titleLanguageMapProvider)[item.id];
    final globalLang = ref.read(preferredAudioLanguageProvider);
    final preferredLang = perTitleLang ?? (globalLang == 'Auto' ? 'Hindi' : globalLang);
    final qualityCap = ref.read(playbackQualityProvider);
    final resumeEntry = ref
        .read(continueWatchingProvider)
        .where((e) => e.item.id == item.id && (episodeId == null || e.episodeId == episodeId))
        .firstOrNull;

    try {
      final sources = await bridge.loadSources(widget.item.id, episodeId: episodeId);
      if (!mounted) return;
      if (sources.isEmpty) {
        setState(() => _resolvingPlay = false);
        _openSourcePicker(episodeId: episodeId);
        return;
      }
      final sorted = sortPreferredSources(
        sources,
        preferredLang: preferredLang,
        qualityCap: qualityCap,
      );
      final bestLang = detectClientLanguage(sorted.first);
      if (preferredLang == 'Hindi' && bestLang != 'Hindi' && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: context.scene.ink,
            content: Text(
              'Hindi not available — playing $bestLang',
              style: TextStyle(color: context.scene.paper),
            ),
          ),
        );
      }
      PlaybackResult? result;
      for (final candidate in sorted) {
        try {
          result = await bridge.play(
            widget.item.id,
            episodeId: episodeId,
            sourceId: candidate.id,
            resumePositionMs: resumeEntry?.positionMs,
          );
          break;
        } on BridgeError {
          // Try next ranked source before falling back to the stream sheet.
        }
      }
      if (!mounted) return;
      if (result == null) {
        setState(() => _resolvingPlay = false);
        _openSourcePicker(episodeId: episodeId);
        return;
      }
      _recordPlaybackResult(item, result);
    } on BridgeError catch (_) {
      if (mounted) _openSourcePicker(episodeId: episodeId);
    } finally {
      if (mounted) setState(() => _resolvingPlay = false);
    }
  }

  Future<void> _openSourcePicker({String? episodeId}) async {
    final bridge = ref.read(sceneBridgeClientProvider);
    final item = _detail?.item ?? widget.item;
    final perTitleLang = ref.read(titleLanguageMapProvider)[item.id];
    final globalLang = ref.read(preferredAudioLanguageProvider);
    final preferredLang = perTitleLang ?? (globalLang == 'Auto' ? 'Hindi' : globalLang);
    final resumeEntry = ref
        .read(continueWatchingProvider)
        .where((e) => e.item.id == item.id && (episodeId == null || e.episodeId == episodeId))
        .firstOrNull;

    await showOriginSheet<void>(
      context: context,
      originKey: _sourcesBtnKey,
      builder: (_) => _SourcePickerSheet(
        mediaId: widget.item.id,
        episodeId: episodeId,
        title: item.title,
        preferredLanguage: preferredLang,
        resumePositionMs: resumeEntry?.positionMs,
        bridge: bridge,
        onLanguagePicked: (lang) {
          ref.read(titleLanguageMapProvider.notifier).update((map) {
            final next = Map<String, String>.from(map);
            next[item.id] = lang;
            return next;
          });
        },
        onPlaybackDone: (result) => _recordPlaybackResult(item, result),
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
      body: Stack(
        children: [
          CustomScrollView(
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

                // Overlapping Editorial Poster + Title block (Apple TV x MUBI)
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
                      Container(
                        width: 116,
                        height: 170,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: p.hairline, width: 1),
                          boxShadow: const [SceneDimens.warmShadow],
                        ),
                        child: ScenePoster(item: item, borderRadius: 13),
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
                                (detail?.contentRating != null &&
                                    detail!.contentRating!.isNotEmpty)) ...[
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  if (item.score != null && item.score! > 0)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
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
                                            size: 14,
                                          ),
                                          const SizedBox(width: 3),
                                          Text(
                                            item.score!.toStringAsFixed(1),
                                            style: TextStyle(
                                              color: p.ink,
                                              fontWeight: FontWeight.w700,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  if (detail?.contentRating != null &&
                                      detail!.contentRating!.isNotEmpty)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: p.paperGlass,
                                        border: Border.all(color: p.hairline),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        detail.contentRating!,
                                        style: TextStyle(
                                          color: p.inkMuted,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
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
                        child: MorphingProgressButton(
                          state: _resolvingPlay
                              ? MorphButtonState.loading
                              : MorphButtonState.idle,
                          idleLabel: 'Play',
                          icon: Icons.play_arrow_rounded,
                          onPressed: (_loading || _resolvingPlay)
                              ? null
                              : () {
                                  final firstEpId = detail != null &&
                                          detail.seasons.isNotEmpty &&
                                          detail.seasons.first.episodes
                                              .isNotEmpty
                                      ? detail.seasons.first.episodes.first.id
                                      : null;
                                  _playWithPreferredLanguage(
                                      episodeId: firstEpId);
                                },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Consumer(
                        builder: (ctx, dRef, _) {
                          final firstEp = detail != null &&
                                  detail.seasons.isNotEmpty &&
                                  detail.seasons.first.episodes.isNotEmpty
                              ? detail.seasons.first.episodes.first
                              : null;
                          final downloads = dRef.watch(downloadsProvider);
                          final rec = downloads
                              .where((d) =>
                                  d.mediaId == item.id &&
                                  (firstEp == null || d.episodeId == firstEp.id))
                              .firstOrNull;
                          final isDone = rec?.isCompleted ?? false;
                          final isBusy = rec?.isDownloading ?? false;
                          return _LabeledCircleBtn(
                            key: _sourcesBtnKey,
                            icon: isDone
                                ? Icons.download_done_rounded
                                : (isBusy
                                    ? Icons.downloading_rounded
                                    : Icons.download_rounded),
                            label: isDone
                                ? 'Saved'
                                : (isBusy
                                    ? '${((rec?.progress ?? 0) * 100).round()}%'
                                    : 'Download'),
                            onTap: _loading
                                ? () {}
                                : () {
                                    if (isDone && rec != null) {
                                      dRef
                                          .read(downloadsProvider.notifier)
                                          .playOffline(rec.id);
                                      return;
                                    }
                                    if (isBusy && rec != null) {
                                      dRef
                                          .read(downloadsProvider.notifier)
                                          .pause(rec.id);
                                      return;
                                    }
                                    dRef
                                        .read(downloadsProvider.notifier)
                                        .startDownload(
                                          mediaId: item.id,
                                          episodeId: firstEp?.id,
                                          title: item.title,
                                          subtitle: firstEp != null
                                              ? (firstEp.title ?? 'Episode ${firstEp.number ?? 1}')
                                              : 'Movie',
                                          posterUrl: item.posterUrl,
                                        );
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        backgroundColor: p.ink,
                                        content: Text(
                                          'Downloading ${item.title}…',
                                          style: TextStyle(color: p.paper),
                                        ),
                                      ),
                                    );
                                  },
                          );
                        },
                      ),
                      const SizedBox(width: 10),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: inList
                                  ? p.cinemaRed.withValues(alpha: 0.14)
                                  : p.paperGlass,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: inList ? p.cinemaRed : p.hairline,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: LiquidHeartButton(
                              isFavorite: inList,
                              size: 20,
                              onToggle: () {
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
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'My List',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(fontSize: 11),
                          ),
                        ],
                      ),
                      const SizedBox(width: 10),
                      _LabeledCircleBtn(
                        key: _logBtnKey,
                        icon: Icons.star_border_rounded,
                        label: 'Log',
                        onTap: () => showOriginSheet<void>(
                          context: context,
                          originKey: _logBtnKey,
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
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Episodes', style: textTheme.titleLarge),
                          TextButton.icon(
                            onPressed: () {
                              final season = detail.seasons[_selectedSeasonIndex
                                  .clamp(0, detail.seasons.length - 1)];
                              final notifier =
                                  ref.read(downloadsProvider.notifier);
                              for (final ep in season.episodes) {
                                final epTitle = ep.title?.isNotEmpty == true
                                    ? ep.title!
                                    : 'Episode ${ep.number ?? ""}';
                                notifier.startDownload(
                                  mediaId: item.id,
                                  episodeId: ep.id,
                                  title: '${item.title} • $epTitle',
                                  subtitle: 'Season ${season.number}',
                                  posterUrl: item.posterUrl,
                                );
                              }
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  backgroundColor: p.ink,
                                  content: Text(
                                    'Queued ${season.episodes.length} episodes for download',
                                    style: TextStyle(color: p.paper),
                                  ),
                                ),
                              );
                            },
                            icon: Icon(Icons.download_for_offline_outlined,
                                size: 18, color: p.cinemaRed),
                            label: Text(
                              'Download Season',
                              style: TextStyle(
                                color: p.cinemaRed,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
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
                          onTap: () =>
                              _playWithPreferredLanguage(episodeId: ep.id),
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
                                IconButton(
                                  tooltip: 'Download episode',
                                  icon: Icon(
                                    Icons.download_rounded,
                                    color: p.inkMuted,
                                    size: 22,
                                  ),
                                  onPressed: () {
                                    ref
                                        .read(downloadsProvider.notifier)
                                        .startDownload(
                                          mediaId: item.id,
                                          episodeId: ep.id,
                                          title: '${item.title} • $epTitle',
                                          subtitle: 'Episode ${epNum ?? ""}',
                                          posterUrl: item.posterUrl,
                                        );
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        backgroundColor: p.ink,
                                        content: Text(
                                          'Downloading $epTitle…',
                                          style: TextStyle(color: p.paper),
                                        ),
                                      ),
                                    );
                                  },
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
          if (_resolvingPlay)
            Positioned.fill(
              child: _SkeletonPlayingScreen(title: item.title),
            ),
        ],
      ),
    );
  }
}

class _SkeletonPlayingScreen extends StatelessWidget {
  const _SkeletonPlayingScreen({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final p = context.scene;
    return Container(
      color: p.paper,
      child: SafeArea(
        child: ListView(
          physics: const NeverScrollableScrollPhysics(),
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Container(
                color: const Color(0xFF14100C),
                alignment: Alignment.center,
                child: const SceneBlobLoading(size: 25),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: p.ink,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const SkeletonBox(width: 180, height: 14, radius: 6),
                  const SizedBox(height: 18),
                  const Row(
                    children: [
                      Expanded(
                        child: SkeletonBox(
                          width: double.infinity,
                          height: 44,
                          radius: 14,
                        ),
                      ),
                      SizedBox(width: 10),
                      SkeletonBox(width: 44, height: 44, radius: 22),
                      SizedBox(width: 10),
                      SkeletonBox(width: 44, height: 44, radius: 22),
                    ],
                  ),
                  const SizedBox(height: 24),
                  const SkeletonBox(width: 140, height: 18, radius: 6),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 150,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: 4,
                      separatorBuilder: (_, __) => const SizedBox(width: 12),
                      itemBuilder: (_, __) => const SkeletonBox(
                        width: 104,
                        height: 150,
                        radius: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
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
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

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
              color: p.paperGlass,
              shape: BoxShape.circle,
              border: Border.all(color: p.hairline),
            ),
            child: Icon(icon, color: p.ink, size: 22),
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
    required this.preferredLanguage,
    required this.resumePositionMs,
    required this.bridge,
    required this.onLanguagePicked,
    required this.onPlaybackDone,
  });

  final String mediaId;
  final String? episodeId;
  final String title;
  final String preferredLanguage;
  final int? resumePositionMs;
  final SceneBridgeClient bridge;
  final ValueChanged<String> onLanguagePicked;
  final ValueChanged<PlaybackResult> onPlaybackDone;

  @override
  State<_SourcePickerSheet> createState() => _SourcePickerSheetState();
}

class _SourcePickerSheetState extends State<_SourcePickerSheet> {
  List<StreamSource>? _sources;
  String? _error;
  bool _loading = true;
  String _langFilter = 'Hindi';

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
      final hasHindi =
          sources.any((s) => detectClientLanguage(s) == 'Hindi');
      final hasPref =
          sources.any((s) => detectClientLanguage(s) == widget.preferredLanguage);
      setState(() {
        _sources = sources;
        _langFilter = hasPref
            ? widget.preferredLanguage
            : (hasHindi ? 'Hindi' : 'All');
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
    final lang = detectClientLanguage(source);
    if (lang != 'Other') {
      widget.onLanguagePicked(lang);
    }
    try {
      final result = await widget.bridge.play(
        widget.mediaId,
        episodeId: widget.episodeId,
        sourceId: source.id,
        resumePositionMs: widget.resumePositionMs,
      );
      widget.onPlaybackDone(result);
      if (mounted) Navigator.of(context).pop();
    } on BridgeError catch (e) {
      if (!mounted) return;
      setState(() => _error = e.humanMessage);
    }
  }

  List<StreamSource> _filteredAndSorted(List<StreamSource> all) {
    final filtered = _langFilter == 'All'
        ? List<StreamSource>.from(all)
        : all
            .where((s) => detectClientLanguage(s) == _langFilter)
            .toList();
    filtered.sort((a, b) {
      final langA = detectClientLanguage(a);
      final langB = detectClientLanguage(b);
      if (langA != langB) {
        if (langA == 'Hindi') return -1;
        if (langB == 'Hindi') return 1;
      }
      final qCmp =
          parseQualityRank(b.quality).compareTo(parseQualityRank(a.quality));
      if (qCmp != 0) return qCmp;
      return a.name.compareTo(b.name);
    });
    return filtered;
  }

  void _showSourceActions(StreamSource source) {
    final p = context.scene;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: p.paperRaised,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(SceneDimens.radiusSheetTop),
        ),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                source.name,
                style: TextStyle(
                  fontFamily: 'serif',
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: p.ink,
                ),
              ),
              const SizedBox(height: 10),
              ListTile(
                leading: Icon(Icons.play_arrow_rounded, color: p.cinemaRed),
                title: Text('Play stream', style: TextStyle(color: p.ink)),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _play(source);
                },
              ),
              ListTile(
                leading: Icon(Icons.copy_rounded, color: p.inkMuted),
                title: Text('Copy stream info', style: TextStyle(color: p.ink)),
                onTap: () {
                  Clipboard.setData(
                    ClipboardData(
                      text: '${source.name} (${source.quality ?? 'Auto'})',
                    ),
                  );
                  Navigator.of(ctx).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Stream info copied')),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.scene;
    final textTheme = Theme.of(context).textTheme;
    final all = _sources ?? const <StreamSource>[];
    final hindiCount =
        all.where((s) => detectClientLanguage(s) == 'Hindi').length;
    final engCount =
        all.where((s) => detectClientLanguage(s) == 'English').length;
    final displayed = _filteredAndSorted(all);
    final bestHindiId = all
        .where((s) => detectClientLanguage(s) == 'Hindi')
        .fold<StreamSource?>(null, (best, cur) {
      if (best == null) return cur;
      return parseQualityRank(cur.quality) > parseQualityRank(best.quality)
          ? cur
          : best;
    })?.id;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.78,
        ),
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
                Text(
                  'Select Stream',
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: p.ink,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  widget.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(color: p.inkMuted),
                ),
                const SizedBox(height: 14),
                if (_loading) ...[
                  Text(
                    'Finding streams…',
                    style: textTheme.bodySmall?.copyWith(color: p.inkMuted),
                  ),
                  const SizedBox(height: 12),
                  const SkeletonBox(width: double.infinity, height: 64),
                  const SizedBox(height: 8),
                  const SkeletonBox(width: double.infinity, height: 64),
                  const SizedBox(height: 8),
                  const SkeletonBox(width: double.infinity, height: 64),
                ] else if (_error != null || all.isEmpty) ...[
                  Text(
                    _error ?? 'No streams found',
                    style: textTheme.bodyMedium?.copyWith(color: p.cinemaRed),
                  ),
                  const SizedBox(height: 14),
                  SceneOutlineButton(label: 'Retry', onPressed: _fetch),
                ] else ...[
                  Builder(
                    builder: (_) {
                      final opts = <(String key, String label)>[
                        if (hindiCount > 0) ('Hindi', 'Hindi · $hindiCount'),
                        if (engCount > 0) ('English', 'English · $engCount'),
                        ('All', 'All · ${all.length}'),
                      ];
                      final selIdx = opts
                          .indexWhere((e) => e.$1 == _langFilter)
                          .clamp(0, opts.length - 1);
                      return SceneSegmentedPillBar(
                        labels: opts.map((e) => e.$2).toList(),
                        selectedIndex: selIdx,
                        onSelected: (i) =>
                            setState(() => _langFilter = opts[i].$1),
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  ...displayed.map((s) {
                    final isRecommended = s.id == bestHindiId;
                    final lang = detectClientLanguage(s);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Material(
                        color: p.paper,
                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(SceneDimens.radiusCard),
                          side: BorderSide(
                            color: isRecommended ? p.cinemaRed : p.hairline,
                            width: isRecommended ? 1.2 : 1,
                          ),
                        ),
                        child: InkWell(
                          borderRadius:
                              BorderRadius.circular(SceneDimens.radiusCard),
                          onTap: () => _play(s),
                          onLongPress: () => _showSourceActions(s),
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 64),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      if (isRecommended)
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(bottom: 2),
                                          child: Text(
                                            'RECOMMENDED',
                                            style: TextStyle(
                                              color: p.cinemaRed,
                                              fontSize: 9,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 1.0,
                                            ),
                                          ),
                                        ),
                                      Text(
                                        s.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: p.ink,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Row(
                                        children: [
                                          if (s.quality != null &&
                                              s.quality!.isNotEmpty) ...[
                                            Text(
                                              s.quality!,
                                              style: TextStyle(
                                                color: p.cinemaRed,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                          ],
                                          Text(
                                            lang,
                                            style: textTheme.bodySmall
                                                ?.copyWith(color: p.inkMuted),
                                          ),
                                          if (s.sizeLabel != null &&
                                              s.sizeLabel!.isNotEmpty) ...[
                                            const SizedBox(width: 8),
                                            Text(
                                              s.sizeLabel!,
                                              style: textTheme.bodySmall
                                                  ?.copyWith(color: p.inkMuted),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: p.paperRaised,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: p.hairline),
                                  ),
                                  child: Icon(
                                    Icons.play_arrow_rounded,
                                    color: p.cinemaRed,
                                    size: 20,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
