import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/scene_tokens.dart';
import '../../data/bridge/bridge_error.dart';
import '../../data/bridge/scene_bridge.g.dart';
import '../../data/catalogue/catalogue_repository.dart';
import '../../data/tmdb/tmdb_service.dart';
import '../../shared/widgets/scene_components.dart';
import '../../shared/widgets/scene_poster.dart';
import '../detail/detail_screen.dart';

class PersonScreen extends ConsumerStatefulWidget {
  const PersonScreen({super.key, required this.actor});

  final Actor actor;

  @override
  ConsumerState<PersonScreen> createState() => _PersonScreenState();
}

class _PersonScreenState extends ConsumerState<PersonScreen> {
  List<MediaItem> _results = const [];
  String? _tmdbProfileUrl;
  bool _loading = true;
  bool _resolvingTap = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadMore();
  }

  Future<void> _loadMore() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final tmdb = await TmdbService.instance
          .fetchActorFilmography(widget.actor.name);
      if (tmdb != null && tmdb.items.isNotEmpty) {
        if (!mounted) return;
        setState(() {
          _results = tmdb.items;
          _tmdbProfileUrl = tmdb.profileUrl;
          _loading = false;
        });
        return;
      }
      final items = await ref
          .read(catalogueRepositoryProvider)
          .searchActorFilmography(widget.actor.name);
      if (!mounted) return;
      setState(() {
        _results = items;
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

  Future<void> _openTitle(MediaItem item) async {
    if (_resolvingTap) return;
    if (item.providerId != 'tmdb') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => DetailScreen(item: item)),
      );
      return;
    }
    setState(() => _resolvingTap = true);
    try {
      final resolved =
          await ref.read(catalogueRepositoryProvider).resolveTmdbItem(item);
      if (!mounted) return;
      if (resolved == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: context.scene.ink,
            content: Text(
              '"${item.title}" not available on installed extensions',
              style: TextStyle(color: context.scene.paper),
            ),
          ),
        );
        return;
      }
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => DetailScreen(item: resolved)),
      );
    } finally {
      if (mounted) setState(() => _resolvingTap = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.scene;
    final textTheme = Theme.of(context).textTheme;
    final initial = widget.actor.name.isNotEmpty
        ? widget.actor.name[0].toUpperCase()
        : '?';

    return Scaffold(
      backgroundColor: p.paper,
      appBar: AppBar(
        backgroundColor: p.paper,
        foregroundColor: p.ink,
        elevation: 0,
        title: Text(widget.actor.name, style: textTheme.titleLarge),
      ),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(SceneDimens.screenPadding),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 34,
                    backgroundColor: p.paperRaised,
                    backgroundImage: (_tmdbProfileUrl ?? widget.actor.imageUrl) !=
                                null &&
                            (_tmdbProfileUrl ?? widget.actor.imageUrl)!
                                .isNotEmpty
                        ? CachedNetworkImageProvider(
                            (_tmdbProfileUrl ?? widget.actor.imageUrl)!,
                          )
                        : null,
                    child: ((_tmdbProfileUrl ?? widget.actor.imageUrl) == null ||
                            (_tmdbProfileUrl ?? widget.actor.imageUrl)!.isEmpty)
                        ? Text(
                            initial,
                            style: TextStyle(
                              fontFamily: 'serif',
                              color: p.cinemaRed,
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(widget.actor.name, style: textTheme.titleLarge),
                        const SizedBox(height: 4),
                        Text(
                          'Titles matching "${widget.actor.name}"',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_loading)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: CircularProgressIndicator(color: p.cinemaRed),
              ),
            )
          else if (_error != null)
            SliverFillRemaining(
              hasScrollBody: false,
              child: SceneEmptyState(
                icon: Icons.error_outline_rounded,
                title: _error!,
                actionLabel: 'Retry',
                onAction: _loadMore,
              ),
            )
          else if (_results.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 96,
                        height: 96,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: p.paperRaised,
                          border: Border.all(color: p.hairline, width: 1.5),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Image.asset(
                          'assets/avatars/avatar_male_1_popcorn.webp',
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No titles found for "${widget.actor.name}"',
                        textAlign: TextAlign.center,
                        style: textTheme.titleMedium?.copyWith(color: p.ink),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'No installed extension returned filmography results.',
                        textAlign: TextAlign.center,
                        style: textTheme.bodySmall?.copyWith(color: p.inkMuted),
                      ),
                      const SizedBox(height: 16),
                      OutlinedButton.icon(
                        onPressed: _loadMore,
                        icon: Icon(Icons.refresh_rounded, color: p.cinemaRed),
                        label: Text(
                          'Retry',
                          style: TextStyle(color: p.cinemaRed),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: p.hairline),
                          backgroundColor: p.paperRaised,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.symmetric(
                horizontal: SceneDimens.screenPadding,
              ),
              sliver: SliverGrid(
                delegate: SliverChildBuilderDelegate(
                  (ctx, idx) {
                    final item = _results[idx];
                    return _FilmographyCard(
                      item: item,
                      onTap: () => _openTitle(item),
                    );
                  },
                  childCount: _results.length,
                ),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  childAspectRatio: 0.54,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 14,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FilmographyCard extends StatelessWidget {
  const _FilmographyCard({required this.item, required this.onTap});

  final MediaItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.scene;
    final parts = <String>[
      if (item.year != null) '${item.year}',
      if (item.score != null && item.score! > 0)
        '★ ${item.score!.toStringAsFixed(1)}',
    ];
    final sub = parts.isNotEmpty ? parts.join(' • ') : item.type.name;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(SceneDimens.radiusPoster),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(SceneDimens.radiusPoster),
                boxShadow: const [SceneDimens.warmShadow],
              ),
              child: ScenePoster(item: item),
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
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: p.inkMuted,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
