import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/scene_tokens.dart';
import '../../data/bridge/bridge_error.dart';
import '../../data/bridge/scene_bridge.g.dart';
import '../../data/bridge/scene_bridge_client.dart';
import '../extensions/extensions_screen.dart';

class Phase1ProofScreen extends ConsumerStatefulWidget {
  const Phase1ProofScreen({super.key});

  @override
  ConsumerState<Phase1ProofScreen> createState() => _Phase1ProofScreenState();
}

class _Phase1ProofScreenState extends ConsumerState<Phase1ProofScreen> {
  CoreInfo? _coreInfo;
  List<ProviderInfo> _providers = const [];
  String? _selectedProviderId;
  List<HomeSection> _sections = const [];
  List<MediaItem>? _searchResults;
  BridgeError? _error;
  bool _loading = true;
  String? _statusMessage;

  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadInitial();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadInitial() async {
    setState(() {
      _loading = true;
      _error = null;
      _searchResults = null;
    });
    final bridge = ref.read(sceneBridgeClientProvider);
    try {
      final core = await bridge.getCoreInfo();
      final providers = await bridge.listProviders();
      final firstWithHome = providers.firstWhere(
        (p) => p.hasMainPage,
        orElse: () => providers.first,
      );
      HomePageResult? home;
      if (firstWithHome.hasMainPage) {
        home = await bridge.getHomeSections(firstWithHome.id, page: 1);
      }
      if (!mounted) return;
      setState(() {
        _coreInfo = core;
        _providers = providers;
        _selectedProviderId = firstWithHome.id;
        _sections = home?.sections ?? const [];
        _loading = false;
      });
    } on BridgeError catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _selectProvider(String providerId) async {
    setState(() {
      _selectedProviderId = providerId;
      _loading = true;
      _error = null;
      _searchResults = null;
    });
    final bridge = ref.read(sceneBridgeClientProvider);
    try {
      final home = await bridge.getHomeSections(providerId, page: 1);
      if (!mounted) return;
      setState(() {
        _sections = home.sections;
        _loading = false;
      });
    } on BridgeError catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _sections = const [];
        _loading = false;
      });
    }
  }

  Future<void> _runSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      setState(() => _searchResults = null);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final bridge = ref.read(sceneBridgeClientProvider);
    try {
      final results = await bridge.search(trimmed);
      if (!mounted) return;
      setState(() {
        _searchResults = results;
        _loading = false;
      });
    } on BridgeError catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _openExtensions() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ExtensionsScreen()),
    );
    if (mounted) {
      await _loadInitial();
    }
  }

  Future<void> _openTitleSheet(MediaItem item) async {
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
      builder: (sheetCtx) => _TitlePlaybackSheet(
        item: item,
        bridge: bridge,
        onPlaybackFinished: (result) {
          if (!mounted) return;
          setState(() {
            _statusMessage =
                'Played ${item.title}: ${(result.positionMs / 1000).round()}s'
                '${result.completed ? " (Completed)" : ""}';
          });
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: SceneColors.bg,
      body: SafeArea(
        child: RefreshIndicator(
          color: SceneColors.butter,
          backgroundColor: SceneColors.surface,
          onRefresh: _loadInitial,
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    SceneDimens.screenPadding,
                    16,
                    SceneDimens.screenPadding,
                    12,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('SCENE', style: textTheme.displayMedium),
                          IconButton(
                            tooltip: 'Manage extensions',
                            onPressed: _openExtensions,
                            icon: const Icon(
                              Icons.extension_rounded,
                              color: SceneColors.butter,
                            ),
                          ),
                        ],
                      ),
                      if (_coreInfo != null)
                        Text(
                          'Core ${_coreInfo!.coreVersion} · '
                          '${_coreInfo!.pluginCount} plugins · '
                          'Bridge v${_coreInfo!.bridgeVersion}',
                          style: textTheme.bodySmall,
                        ),
                      if (_statusMessage != null) ...[
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: SceneColors.surfaceRaised,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            _statusMessage!,
                            style: textTheme.bodySmall?.copyWith(
                              color: SceneColors.success,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      TextField(
                        controller: _searchController,
                        onSubmitted: _runSearch,
                        style: const TextStyle(color: SceneColors.cream),
                        decoration: InputDecoration(
                          hintText: 'Search across installed providers…',
                          hintStyle: const TextStyle(color: SceneColors.creamMuted),
                          filled: true,
                          fillColor: SceneColors.surface,
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            color: SceneColors.creamMuted,
                          ),
                          suffixIcon: _searchController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(
                                    Icons.clear_rounded,
                                    color: SceneColors.creamMuted,
                                  ),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _searchResults = null);
                                  },
                                )
                              : null,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(
                              SceneDimens.radiusButton,
                            ),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      if (_providers.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 38,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: _providers.length,
                            separatorBuilder: (_, __) => const SizedBox(width: 8),
                            itemBuilder: (_, idx) {
                              final p = _providers[idx];
                              final selected = p.id == _selectedProviderId;
                              return ChoiceChip(
                                label: Text(p.name),
                                selected: selected,
                                selectedColor: SceneColors.butter,
                                backgroundColor: SceneColors.surfaceRaised,
                                labelStyle: TextStyle(
                                  color: selected
                                      ? SceneColors.bg
                                      : SceneColors.cream,
                                  fontWeight: FontWeight.w600,
                                ),
                                onSelected: (_) => _selectProvider(p.id),
                              );
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (_loading)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: CircularProgressIndicator(color: SceneColors.butter),
                  ),
                )
              else if (_error != null)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _ErrorStateView(
                    error: _error!,
                    onRetry: _loadInitial,
                    onOpenExtensions: _openExtensions,
                  ),
                )
              else if (_searchResults != null)
                SliverPadding(
                  padding: const EdgeInsets.all(SceneDimens.screenPadding),
                  sliver: _searchResults!.isEmpty
                      ? SliverToBoxAdapter(
                          child: Text(
                            'No results found.',
                            style: textTheme.bodyMedium,
                          ),
                        )
                      : SliverGrid(
                          delegate: SliverChildBuilderDelegate(
                            (ctx, idx) => _MediaPosterCard(
                              item: _searchResults![idx],
                              onTap: () => _openTitleSheet(_searchResults![idx]),
                            ),
                            childCount: _searchResults!.length,
                          ),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            childAspectRatio: 0.62,
                            crossAxisSpacing: 10,
                            mainAxisSpacing: 12,
                          ),
                        ),
                )
              else if (_sections.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Text(
                      'No home sections returned by this provider.',
                      style: textTheme.bodyMedium,
                    ),
                  ),
                )
              else
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (ctx, idx) {
                      final section = _sections[idx];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 24),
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
                            const SizedBox(height: 10),
                            SizedBox(
                              height: section.horizontalImages ? 140 : 196,
                              child: ListView.separated(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: SceneDimens.screenPadding,
                                ),
                                scrollDirection: Axis.horizontal,
                                itemCount: section.items.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(width: 10),
                                itemBuilder: (_, itemIdx) {
                                  final item = section.items[itemIdx];
                                  return SizedBox(
                                    width: section.horizontalImages ? 220 : 122,
                                    child: _MediaPosterCard(
                                      item: item,
                                      onTap: () => _openTitleSheet(item),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                    childCount: _sections.length,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MediaPosterCard extends StatelessWidget {
  const _MediaPosterCard({
    required this.item,
    required this.onTap,
  });

  final MediaItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(SceneDimens.radiusPoster),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(SceneDimens.radiusPoster),
              child: item.posterUrl != null && item.posterUrl!.isNotEmpty
                  ? CachedNetworkImage(
                      imageUrl: item.posterUrl!,
                      httpHeaders: item.posterHeaders,
                      fit: BoxFit.cover,
                      width: double.infinity,
                      errorWidget: (_, __, ___) => _TitleBlockFallback(item: item),
                    )
                  : _TitleBlockFallback(item: item),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            item.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: SceneColors.cream,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }
}

class _TitleBlockFallback extends StatelessWidget {
  const _TitleBlockFallback({required this.item});

  final MediaItem item;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: SceneColors.surfaceRaised,
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text(
            item.title,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: SceneColors.cream,
              fontWeight: FontWeight.w800,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            item.providerId,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: SceneColors.butter,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorStateView extends StatelessWidget {
  const _ErrorStateView({
    required this.error,
    required this.onRetry,
    required this.onOpenExtensions,
  });

  final BridgeError error;
  final VoidCallback onRetry;
  final VoidCallback onOpenExtensions;

  @override
  Widget build(BuildContext context) {
    final isNoExt = error.code == BridgeErrorCode.noExtensions;
    return Padding(
      padding: const EdgeInsets.all(SceneDimens.screenPadding),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            isNoExt ? Icons.extension_off_rounded : Icons.error_outline_rounded,
            size: 48,
            color: isNoExt ? SceneColors.butter : SceneColors.coral,
          ),
          const SizedBox(height: 16),
          Text(
            error.humanMessage,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: 20),
          if (isNoExt) ...[
            FilledButton(
              onPressed: onOpenExtensions,
              child: const Text('Add Repository / Install Extension'),
            ),
            const SizedBox(height: 10),
          ],
          OutlinedButton(
            onPressed: onRetry,
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

class _TitlePlaybackSheet extends StatefulWidget {
  const _TitlePlaybackSheet({
    required this.item,
    required this.bridge,
    required this.onPlaybackFinished,
  });

  final MediaItem item;
  final SceneBridgeClient bridge;
  final ValueChanged<PlaybackResult> onPlaybackFinished;

  @override
  State<_TitlePlaybackSheet> createState() => _TitlePlaybackSheetState();
}

class _TitlePlaybackSheetState extends State<_TitlePlaybackSheet> {
  MediaDetail? _detail;
  List<StreamSource>? _sources;
  String? _selectedEpisodeId;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final detail = await widget.bridge.loadDetail(widget.item.id);
      final firstEp = detail.seasons.isNotEmpty &&
              detail.seasons.first.episodes.isNotEmpty
          ? detail.seasons.first.episodes.first.id
          : null;
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _selectedEpisodeId = firstEp;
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

  Future<void> _fetchSources() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final sources = await widget.bridge.loadSources(
        widget.item.id,
        episodeId: _selectedEpisodeId,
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

  Future<void> _playSource(StreamSource source) async {
    try {
      final result = await widget.bridge.play(
        widget.item.id,
        episodeId: _selectedEpisodeId,
        sourceId: source.id,
      );
      widget.onPlaybackFinished(result);
      if (mounted) Navigator.of(context).pop();
    } on BridgeError catch (e) {
      if (!mounted) return;
      setState(() => _error = e.humanMessage);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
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
            Text(widget.item.title, style: textTheme.displayMedium),
            const SizedBox(height: 6),
            Text(
              widget.item.providerId,
              style: textTheme.bodySmall?.copyWith(color: SceneColors.butter),
            ),
            const SizedBox(height: 12),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: CircularProgressIndicator(color: SceneColors.butter),
                ),
              )
            else if (_error != null) ...[
              Text(
                _error!,
                style: textTheme.bodyMedium?.copyWith(color: SceneColors.coral),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _sources == null ? _load : _fetchSources,
                child: const Text('Retry'),
              ),
            ] else if (_sources != null) ...[
              Text('Select source', style: textTheme.titleLarge),
              const SizedBox(height: 8),
              ..._sources!.map(
                (s) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    s.name,
                    style: const TextStyle(color: SceneColors.cream),
                  ),
                  subtitle: s.quality != null
                      ? Text(
                          s.quality!,
                          style: const TextStyle(color: SceneColors.creamMuted),
                        )
                      : null,
                  trailing: const Icon(
                    Icons.play_arrow_rounded,
                    color: SceneColors.butter,
                  ),
                  onTap: () => _playSource(s),
                ),
              ),
            ] else if (_detail != null) ...[
              if (_detail!.plot != null && _detail!.plot!.isNotEmpty) ...[
                Text(
                  _detail!.plot!,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodyMedium,
                ),
                const SizedBox(height: 12),
              ],
              if (_detail!.seasons.isNotEmpty) ...[
                Text('Episodes', style: textTheme.titleLarge),
                const SizedBox(height: 8),
                SizedBox(
                  height: 40,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _detail!.seasons.first.episodes.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, idx) {
                      final ep = _detail!.seasons.first.episodes[idx];
                      final selected = ep.id == _selectedEpisodeId;
                      return ChoiceChip(
                        label: Text('E${ep.number ?? idx + 1}'),
                        selected: selected,
                        selectedColor: SceneColors.butter,
                        backgroundColor: SceneColors.surfaceRaised,
                        labelStyle: TextStyle(
                          color: selected ? SceneColors.bg : SceneColors.cream,
                        ),
                        onSelected: (_) =>
                            setState(() => _selectedEpisodeId = ep.id),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 16),
              ],
              FilledButton(
                onPressed: _fetchSources,
                child: const Text('Play'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
