import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/scene_tokens.dart';
import '../../data/bridge/scene_bridge.g.dart';
import '../../data/catalogue/catalogue_repository.dart';
import '../../shared/widgets/scene_components.dart';
import '../../shared/widgets/scene_poster.dart';
import '../detail/detail_screen.dart';
import '../search/search_screen.dart';

class BrowseScreen extends ConsumerStatefulWidget {
  const BrowseScreen({super.key});

  @override
  ConsumerState<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends ConsumerState<BrowseScreen> {
  static const List<String> _genres = <String>[
    'All',
    'Action',
    'Sci-Fi',
    'Drama',
    'Thriller',
    'Horror',
    'Anime',
    'Comedy',
  ];

  static const List<_MoodCardData> _moods = <_MoodCardData>[
    _MoodCardData(
      title: 'Midnight Neon',
      subtitle: 'Cyberpunk, noir & synth',
      query: 'Sci-Fi',
      accent: Color(0xFF2B4C7E),
    ),
    _MoodCardData(
      title: 'Slow Burn',
      subtitle: 'Layered mysteries & tension',
      query: 'Thriller',
      accent: Color(0xFF7B3E26),
    ),
    _MoodCardData(
      title: 'Late Night Laughs',
      subtitle: 'Smart comedies & comfort',
      query: 'Comedy',
      accent: Color(0xFF2E6F5E),
    ),
    _MoodCardData(
      title: 'Adrenaline Rush',
      subtitle: 'High-stakes action & heists',
      query: 'Action',
      accent: Color(0xFF8C2D2D),
    ),
  ];

  String _selectedGenre = 'All';
  List<HomeSection> _sections = const <HomeSection>[];
  List<MediaItem> _genreItems = const <MediaItem>[];
  bool _loading = true;
  bool _filtering = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadInitial();
  }

  Future<void> _loadInitial() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = ref.read(catalogueRepositoryProvider);
      final cached = await repo.getCachedHomeSections();
      if (mounted && cached.isNotEmpty) {
        setState(() {
          _sections = cached;
          _loading = false;
        });
      }
      final fresh = await repo.getHomeSections();
      if (!mounted) return;
      setState(() {
        _sections = fresh;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _selectGenre(String genre) async {
    if (_selectedGenre == genre) return;
    setState(() {
      _selectedGenre = genre;
      _filtering = genre != 'All';
    });
    if (genre == 'All') {
      setState(() {
        _genreItems = const <MediaItem>[];
        _filtering = false;
      });
      return;
    }
    try {
      final results = await ref.read(catalogueRepositoryProvider).search(genre);
      if (!mounted || _selectedGenre != genre) return;
      setState(() {
        _genreItems = results;
        _filtering = false;
      });
    } catch (_) {
      if (!mounted || _selectedGenre != genre) return;
      setState(() {
        _genreItems = _fallbackFilter(genre);
        _filtering = false;
      });
    }
  }

  List<MediaItem> _fallbackFilter(String genre) {
    final lower = genre.toLowerCase();
    final seen = <String>{};
    final out = <MediaItem>[];
    for (final s in _sections) {
      if (s.name.toLowerCase().contains(lower)) {
        for (final item in s.items) {
          if (seen.add(item.id)) out.add(item);
        }
      }
      for (final item in s.items) {
        if (item.type.name.toLowerCase().contains(lower) ||
            item.title.toLowerCase().contains(lower)) {
          if (seen.add(item.id)) out.add(item);
        }
      }
    }
    return out;
  }

  List<MediaItem> _allUniqueItems() {
    final seen = <String>{};
    final out = <MediaItem>[];
    for (final s in _sections) {
      for (final item in s.items) {
        if (seen.add(item.id)) out.add(item);
      }
    }
    return out;
  }

  void _openDetail(MediaItem item) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DetailScreen(item: item),
      ),
    );
  }

  void _toggleSaved(MediaItem item) {
    ref.read(myListProvider.notifier).update((map) {
      final next = Map<String, MediaItem>.from(map);
      if (next.containsKey(item.id)) {
        next.remove(item.id);
      } else {
        next[item.id] = item;
      }
      return next;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scene = context.scene;
    final myList = ref.watch(myListProvider);
    final displayItems =
        _selectedGenre == 'All' ? _allUniqueItems() : _genreItems;

    return Scaffold(
      backgroundColor: scene.paper,
      body: SafeArea(
        child: RefreshIndicator(
          color: scene.cinemaRed,
          backgroundColor: scene.paperRaised,
          onRefresh: _loadInitial,
          child: CustomScrollView(
            slivers: <Widget>[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Text(
                            'Browse',
                            style: TextStyle(
                              fontFamily: 'serif',
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                              color: scene.ink,
                              letterSpacing: -0.6,
                            ),
                          ),
                          Text(
                            '•',
                            style: TextStyle(
                              fontFamily: 'serif',
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                              color: scene.cinemaRed,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: scene.paperRaised,
                              shape: BoxShape.circle,
                              border: Border.all(color: scene.hairline),
                            ),
                            child: IconButton(
                              padding: EdgeInsets.zero,
                              onPressed: () {
                                Navigator.of(context).push(
                                  buildSearchExpandRoute(
                                    context: context,
                                    sections: _sections,
                                  ),
                                );
                              },
                              icon: Icon(Icons.search_rounded, color: scene.ink),
                              tooltip: 'Search',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'FIND YOUR NEXT • FILM',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.4,
                          color: scene.inkMuted,
                        ),
                      ),
                      const SizedBox(height: 16),
                      GestureDetector(
                        onTap: () {
                          Navigator.of(context).push(
                            buildSearchExpandRoute(
                              context: context,
                              sections: _sections,
                            ),
                          );
                        },
                        child: AbsorbPointer(
                          child: SceneSearchBar(
                            controller: TextEditingController(),
                            hint: 'Search movies, series, directors…',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 54,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
                    itemCount: _genres.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, i) {
                      final genre = _genres[i];
                      return SceneChip(
                        label: genre,
                        selected: _selectedGenre == genre,
                        onTap: () => _selectGenre(genre),
                      );
                    },
                  ),
                ),
              ),
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.only(top: 18, bottom: 10),
                  child: SectionHeader(title: 'Browse by Mood'),
                ),
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 98,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: _moods.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (_, i) {
                      final mood = _moods[i];
                      return _MoodCard(
                        data: mood,
                        onTap: () => _selectGenre(mood.query),
                      );
                    },
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 22, bottom: 12),
                  child: SectionHeader(
                    title: _selectedGenre == 'All'
                        ? 'Curated Catalogue'
                        : '$_selectedGenre Picks',
                    subtitle: '${displayItems.length} titles',
                  ),
                ),
              ),
              if (_loading || _filtering)
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  sliver: SliverGrid(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 14,
                      crossAxisSpacing: 12,
                      childAspectRatio: 0.56,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (_, __) => const SkeletonBox(
                        width: double.infinity,
                        height: double.infinity,
                        radius: SceneDimens.radiusPoster,
                      ),
                      childCount: 9,
                    ),
                  ),
                )
              else if (_error != null && displayItems.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: SceneEmptyState(
                      icon: Icons.movie_filter_outlined,
                      title: 'Nothing loaded yet',
                      subtitle: 'Pull down to refresh the shelf.',
                      actionLabel: 'Retry',
                      onAction: _loadInitial,
                    ),
                  ),
                )
              else if (displayItems.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: SceneEmptyState(
                      icon: Icons.local_movies_outlined,
                      title: 'No $_selectedGenre titles found',
                      subtitle: 'Try another genre or search directly.',
                      actionLabel: 'Show all',
                      onAction: () => _selectGenre('All'),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                  sliver: SliverGrid(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 14,
                      crossAxisSpacing: 12,
                      childAspectRatio: 0.56,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (_, i) {
                        final item = displayItems[i];
                        final saved = myList.containsKey(item.id);
                        return SceneSkeletonReveal(
                          index: i,
                          child: PosterCard(
                            item: item,
                            isSaved: saved,
                            onTap: () => _openDetail(item),
                            onToggleSave: () => _toggleSaved(item),
                          ),
                        );
                      },
                      childCount: displayItems.length,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MoodCardData {
  const _MoodCardData({
    required this.title,
    required this.subtitle,
    required this.query,
    required this.accent,
  });

  final String title;
  final String subtitle;
  final String query;
  final Color accent;
}

class _MoodCard extends StatelessWidget {
  const _MoodCard({required this.data, required this.onTap});

  final _MoodCardData data;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scene = context.scene;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(SceneDimens.radiusCard),
        onTap: onTap,
        child: Ink(
          width: 176,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: scene.paperRaised,
            borderRadius: BorderRadius.circular(SceneDimens.radiusCard),
            border: Border.all(color: scene.hairline),
            boxShadow: const [SceneDimens.warmShadow],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Container(
                width: 28,
                height: 4,
                decoration: BoxDecoration(
                  color: data.accent,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    data.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: scene.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    data.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: scene.inkMuted,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
