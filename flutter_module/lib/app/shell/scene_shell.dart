import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../theme/scene_tokens.dart';
import '../../data/bridge/bridge_error.dart';
import '../../data/bridge/scene_bridge.g.dart';
import '../../data/catalogue/catalogue_repository.dart';
import '../../features/browse/browse_screen.dart';
import '../../features/detail/detail_screen.dart';
import '../../features/discover/discover_screen.dart';
import '../../features/search/search_screen.dart';
import '../../features/splash/splash_screen.dart';
import '../../features/stage/stage_screen.dart';
import '../../shared/widgets/scene_poster.dart';

class SceneShell extends ConsumerStatefulWidget {
  const SceneShell({super.key});

  @override
  ConsumerState<SceneShell> createState() => _SceneShellState();
}

class _SceneShellState extends ConsumerState<SceneShell> {
  int _tabIndex = 0; // 0: Home, 1: Discover, 2: Search, 3: My Space
  bool _stageMode = true;
  bool _showSplash = true;

  List<HomeSection> _sections = const [];
  bool _loading = true;
  BridgeError? _error;

  @override
  void initState() {
    super.initState();
    _loadWithCacheFirst();
  }

  Future<void> _loadWithCacheFirst() async {
    final repo = ref.read(catalogueRepositoryProvider);
    final cached = await repo.getCachedHomeSections();
    if (mounted && cached.isNotEmpty) {
      setState(() {
        _sections = cached;
        _loading = false;
      });
    }
    await _loadCatalogue(forceRefresh: cached.isNotEmpty);
  }

  Future<void> _loadCatalogue({bool forceRefresh = false}) async {
    if (_sections.isEmpty) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final sections = await ref
          .read(catalogueRepositoryProvider)
          .getHomeSections(forceRefresh: forceRefresh);
      if (!mounted) return;
      if (sections.isNotEmpty) {
        setState(() {
          _sections = sections;
          _loading = false;
          _error = null;
        });
      } else {
        setState(() => _loading = false);
      }
    } on BridgeError catch (e) {
      if (!mounted) return;
      setState(() {
        if (_sections.isEmpty) _error = e;
        _loading = false;
      });
    }
  }

  void _openQuickLogSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: SceneColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(SceneDimens.radiusSheetTop),
        ),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(SceneDimens.screenPadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('My List & Journal', style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(
                'Save titles from Stage or Detail using the bookmark icon. '
                'Full rating & watch journal arrives in Phase 3.',
                style: Theme.of(ctx).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  setState(() => _tabIndex = 3);
                },
                child: const Text('Open My Space'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (_loading && _sections.isEmpty) {
      body = const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: SceneColors.butter),
            SizedBox(height: 14),
            Text(
              'Loading SCENE…',
              style: TextStyle(color: SceneColors.creamMuted),
            ),
          ],
        ),
      );
    } else if (_error != null && _sections.isEmpty) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(SceneDimens.screenPadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.wifi_off_rounded,
                size: 48,
                color: SceneColors.butter,
              ),
              const SizedBox(height: 14),
              Text(
                _error!.humanMessage,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () => _loadCatalogue(forceRefresh: true),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    } else {
      body = switch (_tabIndex) {
        0 => Stack(
            children: [
              _stageMode
                  ? StageScreen(
                      sections: _sections,
                      onRefresh: () => _loadCatalogue(forceRefresh: true),
                    )
                  : BrowseScreen(
                      sections: _sections,
                      onRefresh: () => _loadCatalogue(forceRefresh: true),
                    ),
              // Top Stage | Browse toggle
              Positioned(
                top: MediaQuery.of(context).padding.top + 10,
                left: SceneDimens.screenPadding,
                right: SceneDimens.screenPadding,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'SCENE',
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(letterSpacing: 1.4),
                    ),
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: const Color(0xCC1E1812),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        children: [
                          _ModeChip(
                            label: 'Stage',
                            active: _stageMode,
                            onTap: () => setState(() => _stageMode = true),
                          ),
                          _ModeChip(
                            label: 'Browse',
                            active: !_stageMode,
                            onTap: () => setState(() => _stageMode = false),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        1 => DiscoverScreen(sections: _sections),
        2 => SearchScreen(sections: _sections),
        _ => const _MySpaceTab(),
      };
    }

    return Stack(
      children: [
        Scaffold(
          backgroundColor: SceneColors.bg,
          body: body,
          bottomNavigationBar: Container(
            decoration: const BoxDecoration(
              color: SceneColors.surface,
              border: Border(
                top: BorderSide(color: SceneColors.surfaceRaised, width: 1),
              ),
            ),
            child: SafeArea(
              top: false,
              child: SizedBox(
                height: 64,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _NavItem(
                      icon: Icons.theaters_rounded,
                      label: 'Home',
                      active: _tabIndex == 0,
                      onTap: () => setState(() => _tabIndex = 0),
                    ),
                    _NavItem(
                      icon: Icons.explore_rounded,
                      label: 'Discover',
                      active: _tabIndex == 1,
                      onTap: () => setState(() => _tabIndex = 1),
                    ),
                    GestureDetector(
                      onTap: _openQuickLogSheet,
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: const BoxDecoration(
                          color: SceneColors.butter,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.add_rounded,
                          color: SceneColors.bg,
                          size: 28,
                        ),
                      ),
                    ),
                    _NavItem(
                      icon: Icons.search_rounded,
                      label: 'Search',
                      active: _tabIndex == 2,
                      onTap: () => setState(() => _tabIndex = 2),
                    ),
                    _NavItem(
                      icon: Icons.person_rounded,
                      label: 'My Space',
                      active: _tabIndex == 3,
                      onTap: () => setState(() => _tabIndex = 3),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (_showSplash)
          Positioned.fill(
            child: SceneSplashOverlay(
              isReady: !_loading,
              onFinished: () {
                if (mounted) setState(() => _showSplash = false);
              },
            ),
          ),
      ],
    );
  }
}

class _ModeChip extends StatelessWidget {
  const _ModeChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: active ? SceneColors.butter : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? SceneColors.bg : SceneColors.cream,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? SceneColors.butter : SceneColors.creamMuted;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MySpaceTab extends ConsumerWidget {
  const _MySpaceTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final saved = ref.watch(myListProvider).values.toList();

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(SceneDimens.screenPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('My Space', style: textTheme.displayMedium),
            const SizedBox(height: 6),
            Text(
              '${saved.length} saved in My List',
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: 20),
            Expanded(
              child: saved.isEmpty
                  ? Center(
                      child: Text(
                        'Your saved titles will appear here.',
                        style: textTheme.bodyMedium,
                      ),
                    )
                  : GridView.builder(
                      itemCount: saved.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        childAspectRatio: 0.62,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 12,
                      ),
                      itemBuilder: (_, idx) {
                        final item = saved[idx];
                        return InkWell(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => DetailScreen(item: item),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: ScenePoster(item: item)),
                              const SizedBox(height: 6),
                              Text(
                                item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodySmall?.copyWith(
                                  color: SceneColors.cream,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
