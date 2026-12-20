import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/scene_tokens.dart';
import '../../data/bridge/bridge_error.dart';
import '../../data/bridge/scene_bridge.g.dart';
import '../../data/bridge/scene_bridge_client.dart';
import '../../data/catalogue/catalogue_repository.dart';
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
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SceneColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(SceneDimens.radiusSheetTop),
        ),
      ),
      builder: (_) => _SourcePickerSheet(
        mediaId: widget.item.id,
        episodeId: episodeId,
        title: _detail?.item.title ?? widget.item.title,
        bridge: bridge,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
      score: item.score,
      type: item.type,
    );

    return Scaffold(
      backgroundColor: SceneColors.bg,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 340,
            pinned: true,
            backgroundColor: SceneColors.bg,
            foregroundColor: SceneColors.cream,
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  if (backdropUrl != null && backdropUrl.isNotEmpty)
                    CachedNetworkImage(
                      imageUrl: backdropUrl,
                      httpHeaders: item.posterHeaders,
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
                      errorWidget: (_, __, ___) =>
                          ScenePoster(item: item, showTitleFallback: false),
                    )
                  else
                    ScenePoster(item: item, showTitleFallback: false),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.0, 0.55, 1.0],
                        colors: [
                          Color(0x6614100C),
                          Color(0x4D14100C),
                          SceneColors.bg,
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                SceneDimens.screenPadding,
                0,
                SceneDimens.screenPadding,
                32,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.title, style: textTheme.displayMedium),
                  if (meta.isNotEmpty || detail?.contentRating != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      [
                        ...meta,
                        if (detail?.contentRating != null &&
                            detail!.contentRating!.isNotEmpty)
                          detail.contentRating!,
                      ].join(' · '),
                      style: textTheme.bodySmall?.copyWith(
                        color: SceneColors.butter,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  if (detail != null && detail.tags.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: detail.tags
                          .take(5)
                          .map(
                            (tag) => Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: SceneColors.surfaceRaised,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                tag,
                                style: textTheme.labelSmall?.copyWith(
                                  color: SceneColors.cream,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                  const SizedBox(height: 18),
                  // Thumb-zone actions
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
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
                          ),
                          onPressed: () {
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
                          child: Icon(
                            inList
                                ? Icons.bookmark_added_rounded
                                : Icons.bookmark_add_outlined,
                            color: inList
                                ? SceneColors.butter
                                : SceneColors.cream,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_loading) ...[
                    const SizedBox(height: 28),
                    const Center(
                      child:
                          CircularProgressIndicator(color: SceneColors.butter),
                    ),
                  ] else if (_error != null) ...[
                    const SizedBox(height: 20),
                    Text(
                      _error!,
                      style: textTheme.bodyMedium
                          ?.copyWith(color: SceneColors.coral),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: _loadDetail,
                      child: const Text('Retry'),
                    ),
                  ] else if (detail != null) ...[
                    if (detail.plot != null && detail.plot!.isNotEmpty) ...[
                      const SizedBox(height: 24),
                      GestureDetector(
                        onTap: () =>
                            setState(() => _plotExpanded = !_plotExpanded),
                        child: Text(
                          detail.plot!,
                          maxLines: _plotExpanded ? null : 4,
                          overflow: _plotExpanded
                              ? TextOverflow.visible
                              : TextOverflow.ellipsis,
                          style: textTheme.bodyMedium,
                        ),
                      ),
                    ],
                    if (detail.actors.isNotEmpty) ...[
                      const SizedBox(height: 28),
                      Text('Cast', style: textTheme.titleLarge),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 108,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: detail.actors.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 12),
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
                                width: 76,
                                child: Column(
                                  children: [
                                    CircleAvatar(
                                      radius: 28,
                                      backgroundColor:
                                          SceneColors.surfaceRaised,
                                      backgroundImage: actor.imageUrl != null &&
                                              actor.imageUrl!.isNotEmpty
                                          ? CachedNetworkImageProvider(
                                              actor.imageUrl!,
                                            )
                                          : null,
                                      child: (actor.imageUrl == null ||
                                              actor.imageUrl!.isEmpty)
                                          ? Text(
                                              initial,
                                              style: const TextStyle(
                                                color: SceneColors.butter,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            )
                                          : null,
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      actor.name,
                                      maxLines: 2,
                                      textAlign: TextAlign.center,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.labelSmall?.copyWith(
                                        color: SceneColors.cream,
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
                          height: 38,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: detail.seasons.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 8),
                            itemBuilder: (_, idx) {
                              final season = detail.seasons[idx];
                              final selected = idx == _selectedSeasonIndex;
                              return ChoiceChip(
                                label: Text('Season ${season.number}'),
                                selected: selected,
                                selectedColor: SceneColors.butter,
                                backgroundColor: SceneColors.surfaceRaised,
                                labelStyle: TextStyle(
                                  color: selected
                                      ? SceneColors.bg
                                      : SceneColors.cream,
                                  fontWeight: FontWeight.w600,
                                ),
                                onSelected: (_) => setState(
                                  () => _selectedSeasonIndex = idx,
                                ),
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
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Container(
                            width: 44,
                            height: 44,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: SceneColors.surfaceRaised,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '${epNum ?? "•"}',
                              style: const TextStyle(
                                color: SceneColors.butter,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          title: Text(
                            epTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: SceneColors.cream),
                          ),
                          subtitle: ep.plot != null && ep.plot!.isNotEmpty
                              ? Text(
                                  ep.plot!,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.bodySmall,
                                )
                              : null,
                          trailing: const Icon(
                            Icons.play_circle_fill_rounded,
                            color: SceneColors.butter,
                          ),
                          onTap: () => _openSourcePicker(episodeId: ep.id),
                        );
                      }),
                    ],
                    if (detail.recommendations.isNotEmpty) ...[
                      const SizedBox(height: 28),
                      Text('More Like This', style: textTheme.titleLarge),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 196,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: detail.recommendations.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 10),
                          itemBuilder: (_, idx) {
                            final rec = detail.recommendations[idx];
                            return SizedBox(
                              width: 118,
                              child: InkWell(
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => DetailScreen(item: rec),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(child: ScenePoster(item: rec)),
                                    const SizedBox(height: 6),
                                    Text(
                                      rec.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.bodySmall?.copyWith(
                                        color: SceneColors.cream,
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

class _SourcePickerSheet extends StatefulWidget {
  const _SourcePickerSheet({
    required this.mediaId,
    required this.episodeId,
    required this.title,
    required this.bridge,
  });

  final String mediaId;
  final String? episodeId;
  final String title;
  final SceneBridgeClient bridge;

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
      await widget.bridge.play(
        widget.mediaId,
        episodeId: widget.episodeId,
        sourceId: source.id,
      );
      if (mounted) Navigator.of(context).pop();
    } on BridgeError catch (e) {
      if (!mounted) return;
      setState(() => _error = e.humanMessage);
    }
  }

  @override
  Widget build(BuildContext context) {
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
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Center(
                    child: CircularProgressIndicator(color: SceneColors.butter),
                  ),
                )
              else if (_error != null) ...[
                Text(
                  _error!,
                  style: textTheme.bodyMedium?.copyWith(color: SceneColors.coral),
                ),
                const SizedBox(height: 14),
                OutlinedButton(onPressed: _fetch, child: const Text('Retry')),
              ] else if (_sources != null) ...[
                ..._sources!.map(
                  (s) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      s.name,
                      style: const TextStyle(color: SceneColors.cream),
                    ),
                    subtitle: s.quality != null
                        ? Text(s.quality!, style: textTheme.bodySmall)
                        : null,
                    trailing: const Icon(
                      Icons.play_arrow_rounded,
                      color: SceneColors.butter,
                    ),
                    onTap: () => _play(s),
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
