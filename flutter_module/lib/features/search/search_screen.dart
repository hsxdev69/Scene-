import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/scene_tokens.dart';
import '../../data/bridge/scene_bridge.g.dart';
import '../../data/catalogue/catalogue_repository.dart';
import '../../shared/widgets/scene_components.dart';
import '../../shared/widgets/scene_poster.dart';
import '../detail/detail_screen.dart';

/// #3 SEARCH EXPAND — Route wrapper; SearchScreen itself unrolls the circular
/// magnifier icon into the full-width search bar over 380ms easeOutCubic.
Route<void> buildSearchExpandRoute({
  required BuildContext context,
  List<HomeSection> sections = const <HomeSection>[],
}) {
  final disableAnim = MediaQuery.disableAnimationsOf(context);
  return PageRouteBuilder<void>(
    opaque: true,
    transitionDuration:
        disableAnim ? Duration.zero : const Duration(milliseconds: 380),
    reverseTransitionDuration:
        disableAnim ? Duration.zero : const Duration(milliseconds: 380),
    pageBuilder: (_, __, ___) => SearchScreen(sections: sections),
    transitionsBuilder: (ctx, anim, _, child) {
      return FadeTransition(
        opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
        child: child,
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

class _SearchScreenState extends ConsumerState<SearchScreen>
    with SingleTickerProviderStateMixin {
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
  late final FocusNode _focusNode;
  late final AnimationController _expandCtrl;
  Timer? _debounce;
  String _filter = 'All';
  List<MediaItem> _results = const <MediaItem>[];
  bool _searching = false;
  bool _hasSearched = false;
  bool _isFocused = false;
  bool _isClosing = false;
  bool _showStagger = false;
  int _searchSeq = 0;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialQuery ?? '');
    _controller.addListener(_onTextChanged);
    _focusNode = FocusNode()
      ..addListener(() {
        if (mounted) setState(() => _isFocused = _focusNode.hasFocus);
      });
    _expandCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
      reverseDuration: const Duration(milliseconds: 380),
    );

    if ((widget.initialQuery ?? '').trim().isNotEmpty) {
      _runSearch(widget.initialQuery!.trim());
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final disableAnim = MediaQuery.disableAnimationsOf(context);
      if (disableAnim) {
        _expandCtrl.value = 1.0;
        setState(() => _showStagger = true);
        _focusNode.requestFocus();
      } else {
        _expandCtrl.forward().then((_) {
          if (!mounted || _isClosing) return;
          setState(() => _showStagger = true);
          // Open keyboard ONLY after expansion finishes
          _focusNode.requestFocus();
        });
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.removeListener(_onTextChanged);
    _controller.dispose();
    _focusNode.dispose();
    _expandCtrl.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _handleClose() async {
    if (_isClosing) return;
    _isClosing = true;
    final hadFocus = _focusNode.hasFocus;
    _focusNode.unfocus();
    if (hadFocus) {
      await Future<void>.delayed(const Duration(milliseconds: 90));
    }
    if (!mounted) return;
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    if (!disableAnim) {
      await _expandCtrl.reverse();
    }
    if (mounted && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    final q = value.trim();
    if (q.isEmpty) {
      _searchSeq++;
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
    final seq = ++_searchSeq;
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
      final items = await ref
          .read(catalogueRepositoryProvider)
          .searchAllProviders(trimmed);
      if (!mounted || seq != _searchSeq) return;
      setState(() {
        _results = items;
        _searching = false;
      });
    } catch (_) {
      if (!mounted || seq != _searchSeq) return;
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
    final disableAnim = MediaQuery.disableAnimationsOf(context);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleClose();
      },
      child: Scaffold(
        backgroundColor: scene.paper,
        body: SafeArea(
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 14, 10),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final maxW = constraints.maxWidth;
                            return RepaintBoundary(
                              child: AnimatedBuilder(
                                animation: _expandCtrl,
                                builder: (context, _) {
                                  final t = disableAnim
                                      ? 1.0
                                      : Curves.easeOutCubic
                                          .transform(_expandCtrl.value);
                                  final barW = (48.0 + (maxW - 48.0) * t)
                                      .clamp(48.0, maxW);
                                  final hintOpacity = const Interval(
                                    0.6,
                                    1.0,
                                    curve: Curves.easeOut,
                                  ).transform(t);
                                  final borderColor = _isFocused
                                      ? scene.cinemaRed
                                      : scene.hairline;

                                  return Align(
                                    alignment: Alignment.centerRight,
                                    child: AnimatedContainer(
                                      duration: disableAnim
                                          ? Duration.zero
                                          : const Duration(milliseconds: 180),
                                      width: barW,
                                      height: 48,
                                      decoration: BoxDecoration(
                                        color: scene.paperRaised,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        border: Border.all(
                                          color: borderColor,
                                          width: _isFocused ? 1.5 : 1.0,
                                        ),
                                        boxShadow: const [
                                          SceneDimens.warmShadow,
                                        ],
                                      ),
                                      child: Row(
                                        children: <Widget>[
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              left: 13,
                                              right: 8,
                                            ),
                                            child: Icon(
                                              Icons.search_rounded,
                                              color: _isFocused
                                                  ? scene.cinemaRed
                                                  : scene.ink,
                                              size: 21,
                                            ),
                                          ),
                                          if (barW > 90)
                                            Expanded(
                                              child: Opacity(
                                                opacity: hintOpacity,
                                                child: TextField(
                                                  controller: _controller,
                                                  focusNode: _focusNode,
                                                  onChanged: _onChanged,
                                                  onSubmitted: _runSearch,
                                                  style: TextStyle(
                                                    color: scene.ink,
                                                    fontSize: 15,
                                                  ),
                                                  decoration: InputDecoration(
                                                    hintText:
                                                        'Search films, series, actors',
                                                    hintStyle: TextStyle(
                                                      color: scene.inkMuted,
                                                      fontSize: 14,
                                                    ),
                                                    border: InputBorder.none,
                                                    isCollapsed: true,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          AnimatedOpacity(
                                            duration: disableAnim
                                                ? Duration.zero
                                                : const Duration(
                                                    milliseconds: 160),
                                            opacity:
                                                _controller.text.isNotEmpty &&
                                                        barW > 120
                                                    ? 1.0
                                                    : 0.0,
                                            child: _controller.text.isNotEmpty &&
                                                    barW > 120
                                                ? IconButton(
                                                    padding: EdgeInsets.zero,
                                                    constraints:
                                                        const BoxConstraints(
                                                      minWidth: 36,
                                                      minHeight: 36,
                                                    ),
                                                    icon: Icon(
                                                      Icons.close_rounded,
                                                      color: scene.inkMuted,
                                                      size: 19,
                                                    ),
                                                    onPressed: () {
                                                      _controller.clear();
                                                      _onChanged('');
                                                    },
                                                  )
                                                : const SizedBox.shrink(),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    if (canPop) ...<Widget>[
                      const SizedBox(width: 6),
                      TextButton(
                        onPressed: _handleClose,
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
                                padding:
                                    const EdgeInsets.fromLTRB(20, 8, 20, 28),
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
                                          builder: (_) =>
                                              DetailScreen(item: item),
                                        ),
                                      );
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 4),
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
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontFamily: 'serif',
                                                    fontSize: 16,
                                                    fontWeight: FontWeight.w700,
                                                    color: scene.ink,
                                                  ),
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  meta.isNotEmpty
                                                      ? meta
                                                      : 'Film',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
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
                                _SearchStaggerItem(
                                  index: 0,
                                  animate: _showStagger,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 20),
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
                                              .read(searchHistoryProvider
                                                  .notifier)
                                              .state = const <String>[],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                _SearchStaggerItem(
                                  index: 1,
                                  animate: _showStagger,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 20),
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
                                ),
                                const SizedBox(height: 24),
                              ],
                              _SearchStaggerItem(
                                index: history.isNotEmpty ? 2 : 0,
                                animate: _showStagger,
                                child: const SectionHeader(
                                    title: 'Trending searches'),
                              ),
                              const SizedBox(height: 10),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 20),
                                child: Material(
                                  color: scene.paperRaised,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                        SceneDimens.radiusCard),
                                    side: BorderSide(color: scene.hairline),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: Column(
                                    children: List<Widget>.generate(
                                      _trending.length,
                                      (i) {
                                        final term = _trending[i];
                                        final staggerIdx =
                                            (history.isNotEmpty ? 3 : 1) + i;
                                        return _SearchStaggerItem(
                                          index: staggerIdx,
                                          animate: _showStagger,
                                          child: Column(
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
                                          ),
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
      ),
    );
  }
}

class _SearchStaggerItem extends StatefulWidget {
  const _SearchStaggerItem({
    required this.index,
    required this.animate,
    required this.child,
  });

  final int index;
  final bool animate;
  final Widget child;

  @override
  State<_SearchStaggerItem> createState() => _SearchStaggerItemState();
}

class _SearchStaggerItemState extends State<_SearchStaggerItem>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
      value: widget.animate ? 1.0 : 0.0,
    );
  }

  @override
  void didUpdateWidget(covariant _SearchStaggerItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.animate && widget.animate) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _ctrl.value = 1.0;
        return;
      }
      final delayMs = (widget.index.clamp(0, 7)) * 60;
      Future.delayed(Duration(milliseconds: delayMs), () {
        if (mounted) _ctrl.forward();
      });
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, child) {
        final t = Curves.easeOutCubic.transform(_ctrl.value);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 12.0 * (1.0 - t)),
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}
