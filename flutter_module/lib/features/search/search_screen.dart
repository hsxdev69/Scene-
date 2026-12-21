import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/scene_tokens.dart';
import '../../data/bridge/scene_bridge.g.dart';
import '../../data/catalogue/catalogue_repository.dart';
import '../../shared/widgets/scene_components.dart';
import '../../shared/widgets/scene_poster.dart';
import '../detail/detail_screen.dart';

/// #3 SEARCH EXPAND — Unrolls search icon horizontally into full search field (~380ms easeOutCubic).
Route<void> buildSearchExpandRoute({
  required BuildContext context,
  List<HomeSection> sections = const <HomeSection>[],
}) {
  final disableAnim = MediaQuery.disableAnimationsOf(context);
  return PageRouteBuilder<void>(
    transitionDuration:
        disableAnim ? Duration.zero : const Duration(milliseconds: 380),
    reverseTransitionDuration:
        disableAnim ? Duration.zero : const Duration(milliseconds: 300),
    pageBuilder: (_, __, ___) => SearchScreen(sections: sections),
    transitionsBuilder: (ctx, anim, _, child) {
      if (disableAnim) return child;
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: ClipRect(
          child: Align(
            alignment: Alignment.topRight,
            widthFactor: (0.18 + 0.82 * curved.value).clamp(0.18, 1.0),
            child: child,
          ),
        ),
      );
    },
  );
}

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({
    super.key,
    this.initialQuery,
    this.sections = const <HomeSection>[],
  });

  final String? initialQuery;
  final List<HomeSection> sections;

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  static const List<String> _filters = <String>['All', 'Movies', 'Series'];
  static const List<String> _trending = <String>[
    'Dune',
    'Interstellar',
    'Breaking Bad',
    'Blade Runner',
    'Severance',
    'Spider-Man',
  ];

  late final TextEditingController _controller;
  Timer? _debounce;
  String _filter = 'All';
  List<MediaItem> _results = const <MediaItem>[];
  bool _searching = false;
  bool _hasSearched = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialQuery ?? '');
    if ((widget.initialQuery ?? '').trim().isNotEmpty) {
      _runSearch(widget.initialQuery!.trim());
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    final q = value.trim();
    if (q.isEmpty) {
      setState(() {
        _results = const <MediaItem>[];
        _searching = false;
        _hasSearched = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 360), () {
      _runSearch(q);
    });
  }

  Future<void> _runSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    setState(() {
      _searching = true;
      _hasSearched = true;
    });
    ref.read(searchHistoryProvider.notifier).update((list) {
      return <String>[
        trimmed,
        ...list.where((e) => e.toLowerCase() != trimmed.toLowerCase()),
      ].take(10).toList();
    });
    try {
      final items =
          await ref.read(catalogueRepositoryProvider).search(trimmed);
      if (!mounted) return;
      setState(() {
        _results = items;
        _searching = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _results = const <MediaItem>[];
        _searching = false;
      });
    }
  }

  List<MediaItem> _filteredResults() {
    if (_filter == 'All') return _results;
    return _results.where((item) {
      if (_filter == 'Movies') {
        return item.type == MediaType.movie || item.type == MediaType.other;
      }
      return item.type == MediaType.tv || item.type == MediaType.anime;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final scene = context.scene;
    final history = ref.watch(searchHistoryProvider);
    final filtered = _filteredResults();
    final canPop = Navigator.of(context).canPop();

    return Scaffold(
      backgroundColor: scene.paper,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 14, 10),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: SceneSearchBar(
                      controller: _controller,
                      autofocus: canPop,
                      hint: 'Search movies, series, cast…',
                      onChanged: _onChanged,
                      onSubmitted: _runSearch,
                      onClear: () {
                        _controller.clear();
                        _onChanged('');
                      },
                    ),
                  ),
                  if (canPop) ...<Widget>[
                    const SizedBox(width: 6),
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(
                        'Cancel',
                        style: TextStyle(
                          color: scene.cinemaRed,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: _filters.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final label = _filters[i];
                  return SceneChip(
                    label: label,
                    selected: _filter == label,
                    onTap: () => setState(() => _filter = label),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _searching
                  ? ListView.separated(
                      padding: const EdgeInsets.all(20),
                      itemCount: 6,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (_, __) => const SkeletonBox(
                        width: double.infinity,
                        height: 84,
                        radius: SceneDimens.radiusCard,
                      ),
                    )
                  : _hasSearched
                      ? filtered.isEmpty
                          ? const Padding(
                              padding: EdgeInsets.all(20),
                              child: SceneEmptyState(
                                icon: Icons.search_off_rounded,
                                title: 'No matches found',
                                subtitle:
                                    'Try a shorter title or switch the filter to All.',
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                              itemCount: filtered.length,
                              separatorBuilder: (_, __) =>
                                  Divider(color: scene.hairline, height: 18),
                              itemBuilder: (_, i) {
                                final item = filtered[i];
                                final meta = buildMetaTokens(
                                  year: item.year,
                                  type: item.type,
                                  score: item.score,
                                ).join(' • ');
                                return InkWell(
                                  borderRadius: BorderRadius.circular(
                                      SceneDimens.radiusPoster),
                                  onTap: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => DetailScreen(item: item),
                                      ),
                                    );
                                  },
                                  child: Padding(
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 4),
                                    child: Row(
                                      children: <Widget>[
                                        SizedBox(
                                          width: 48,
                                          height: 72,
                                          child: ScenePoster(
                                            item: item,
                                            borderRadius: 8,
                                          ),
                                        ),
                                        const SizedBox(width: 14),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: <Widget>[
                                              Text(
                                                item.title,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontFamily: 'serif',
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.w700,
                                                  color: scene.ink,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                meta.isNotEmpty ? meta : 'Film',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: scene.inkMuted,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Icon(
                                          Icons.chevron_right_rounded,
                                          color: scene.cinemaRed,
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            )
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(0, 12, 0, 28),
                          children: <Widget>[
                            if (history.isNotEmpty) ...<Widget>[
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 20),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: <Widget>[
                                    Text(
                                      'Recent searches',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleLarge,
                                    ),
                                    HoldToConfirmButton(
                                      label: 'Hold to clear',
                                      showHint: true,
                                      onConfirmed: () => ref
                                          .read(searchHistoryProvider.notifier)
                                          .state = const <String>[],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 20),
                                child: Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: history
                                      .map(
                                        (q) => SceneChip(
                                          label: q,
                                          selected: false,
                                          onTap: () {
                                            _controller.text = q;
                                            _runSearch(q);
                                          },
                                        ),
                                      )
                                      .toList(),
                                ),
                              ),
                              const SizedBox(height: 24),
                            ],
                            const SectionHeader(title: 'Trending searches'),
                            const SizedBox(height: 10),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 20),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: scene.paperRaised,
                                  borderRadius: BorderRadius.circular(
                                      SceneDimens.radiusCard),
                                  border: Border.all(color: scene.hairline),
                                ),
                                child: Column(
                                  children: List<Widget>.generate(
                                    _trending.length,
                                    (i) {
                                      final term = _trending[i];
                                      return Column(
                                        children: <Widget>[
                                          ListTile(
                                            dense: true,
                                            leading: Text(
                                              '0${i + 1}',
                                              style: TextStyle(
                                                fontFamily: 'serif',
                                                fontWeight: FontWeight.w700,
                                                color: scene.cinemaRed,
                                              ),
                                            ),
                                            title: Text(
                                              term,
                                              style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                color: scene.ink,
                                              ),
                                            ),
                                            trailing: Icon(
                                              Icons.north_west_rounded,
                                              size: 16,
                                              color: scene.inkMuted,
                                            ),
                                            onTap: () {
                                              _controller.text = term;
                                              _runSearch(term);
                                            },
                                          ),
                                          if (i < _trending.length - 1)
                                            Divider(
                                              height: 1,
                                              indent: 16,
                                              endIndent: 16,
                                              color: scene.hairline,
                                            ),
                                        ],
                                      );
                                    },
                                  ),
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
