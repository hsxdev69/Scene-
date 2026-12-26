import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/bridge/bridge_error.dart';
import '../../data/bridge/scene_bridge.g.dart';
import '../../data/catalogue/catalogue_repository.dart';
import '../../features/browse/browse_screen.dart';
import '../../features/downloads/downloads_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/settings/profile_settings_screen.dart';
import '../../shared/widgets/log_sheet.dart';
import '../../shared/widgets/scene_components.dart';
import '../theme/scene_tokens.dart';

class SceneShell extends ConsumerStatefulWidget {
  const SceneShell({super.key, this.initialIndex = 0});

  final int initialIndex;

  @override
  ConsumerState<SceneShell> createState() => _SceneShellState();
}

class _SceneShellState extends ConsumerState<SceneShell>
    with SingleTickerProviderStateMixin {
  late int _index;
  List<HomeSection> _sections = const <HomeSection>[];
  bool _loadingHome = true;
  String? _homeError;

  late final AnimationController _pillCtrl;
  double _fromSlot = 0;
  double _toSlot = 0;
  final GlobalKey _addBtnKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, 3);
    _fromSlot = _slotForTab(_index).toDouble();
    _toSlot = _fromSlot;
    _pillCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _loadHome();
  }

  @override
  void dispose() {
    _pillCtrl.dispose();
    super.dispose();
  }

  static int _slotForTab(int tabIdx) => tabIdx < 2 ? tabIdx : tabIdx + 1;

  Future<void> _loadHome({bool forceRefresh = false}) async {
    setState(() {
      if (_sections.isEmpty) _loadingHome = true;
      _homeError = null;
    });
    try {
      final repo = ref.read(catalogueRepositoryProvider);
      if (!forceRefresh) {
        final cached = await repo.getCachedHomeSections();
        if (mounted && cached.isNotEmpty) {
          setState(() {
            _sections = cached;
            _loadingHome = false;
          });
        }
      }
      final fresh = await repo.getHomeSections(forceRefresh: forceRefresh);
      if (!mounted) return;
      setState(() {
        _sections = fresh;
        _loadingHome = false;
      });
    } on BridgeError catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingHome = false;
        _homeError = e.message.isNotEmpty ? e.message : e.humanMessage;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingHome = false;
        _homeError = e.toString();
      });
    }
  }

  void _selectTab(int idx) {
    if (_index == idx) return;
    final currentT = _pillCtrl.isAnimating ? _pillCtrl.value : 1.0;
    _fromSlot = _fromSlot + (_toSlot - _fromSlot) * Curves.easeOutCubic.transform(currentT);
    _toSlot = _slotForTab(idx).toDouble();
    setState(() => _index = idx);
    _pillCtrl.forward(from: 0);
  }

  void _openLogSheet() {
    showOriginSheet<void>(
      context: context,
      originKey: _addBtnKey,
      builder: (_) => const LogSheet(),
    );
  }

  Widget _buildHomeTab() {
    final scene = context.scene;
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    Widget child;
    if (_loadingHome && _sections.isEmpty) {
      child = SafeArea(
        key: const ValueKey('home-skeleton'),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const <Widget>[
              SceneWordmark(),
              SizedBox(height: 24),
              SkeletonBox(width: double.infinity, height: 260),
              SizedBox(height: 20),
              SkeletonBox(width: 180, height: 24),
              SizedBox(height: 12),
              SkeletonBox(width: double.infinity, height: 140),
            ],
          ),
        ),
      );
    } else if (_sections.isEmpty && _homeError != null) {
      child = Scaffold(
        key: const ValueKey('home-error'),
        backgroundColor: scene.paper,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: SceneWordmark(),
              ),
              Expanded(
                child: SceneEmptyState(
                  icon: Icons.wifi_off_rounded,
                  title: 'Could not reach the shelf',
                  subtitle: _homeError ?? 'Check your connection and try loading again.',
                  actionLabel: 'Retry',
                  onAction: () => _loadHome(forceRefresh: true),
                ),
              ),
            ],
          ),
        ),
      );
    } else {
      child = HomeScreen(
        key: const ValueKey('home-content'),
        sections: _sections,
        onRefresh: () => _loadHome(forceRefresh: true),
        onOpenProfile: () => _selectTab(3),
      );
    }
    return AnimatedSwitcher(
      duration: disableAnim ? Duration.zero : const Duration(milliseconds: 280),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scene = context.scene;
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      backgroundColor: scene.paper,
      body: IndexedStack(
        index: _index,
        children: <Widget>[
          _buildHomeTab(),
          const BrowseScreen(),
          const DownloadsScreen(),
          const ProfileSettingsScreen(),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              boxShadow: const [SceneDimens.warmShadow],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: 22,
                  sigmaY: 22,
                ),
                child: Container(
                  decoration: BoxDecoration(
                    color: scene.navGlass,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: scene.hairline),
                  ),
                  child: SizedBox(
                    height: 62,
                    child: LayoutBuilder(
              builder: (context, constraints) {
                final slotW = constraints.maxWidth / 5;
                return RepaintBoundary(
                  child: AnimatedBuilder(
                    animation: _pillCtrl,
                    builder: (context, _) {
                      final t = disableAnim ? 1.0 : _pillCtrl.value;
                      final frontT = Curves.easeOutCubic.transform(t);
                      final backT = const Interval(0.18, 1.0, curve: Curves.easeOut).transform(t);
                      final movingRight = _toSlot >= _fromSlot;
                      final leftSlot = movingRight
                          ? _fromSlot + (_toSlot - _fromSlot) * backT
                          : _fromSlot + (_toSlot - _fromSlot) * frontT;
                      final rightSlot = movingRight
                          ? _fromSlot + (_toSlot - _fromSlot) * frontT
                          : _fromSlot + (_toSlot - _fromSlot) * backT;
                      final pillLeft = (leftSlot * slotW + 8).clamp(4.0, constraints.maxWidth - slotW + 8);
                      final pillRight = ((rightSlot + 1) * slotW - 8).clamp(slotW - 8, constraints.maxWidth - 4);
                      final pillW = (pillRight - pillLeft).clamp(slotW - 16, (slotW - 16) * 1.35);

                      return Stack(
                        children: <Widget>[
                          Positioned(
                            left: pillLeft,
                            top: 8,
                            bottom: 8,
                            width: pillW,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: scene.cinemaRed.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                          Row(
                            children: <Widget>[
                              _NavItem(
                                icon: Icons.home_outlined,
                                activeIcon: Icons.home_rounded,
                                label: 'Home',
                                selected: _index == 0,
                                onTap: () => _selectTab(0),
                              ),
                              _NavItem(
                                icon: Icons.explore_outlined,
                                activeIcon: Icons.explore_rounded,
                                label: 'Browse',
                                selected: _index == 1,
                                onTap: () => _selectTab(1),
                              ),
                              Expanded(
                                child: Center(
                                  child: Material(
                                    key: _addBtnKey,
                                    color: scene.cinemaRed,
                                    shape: const CircleBorder(),
                                    elevation: 3,
                                    child: InkWell(
                                      customBorder: const CircleBorder(),
                                      onTap: _openLogSheet,
                                      child: SizedBox(
                                        width: 44,
                                        height: 44,
                                        child: Icon(
                                          Icons.add_rounded,
                                          color: scene.onAccent,
                                          size: 26,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              _NavItem(
                                icon: Icons.download_outlined,
                                activeIcon: Icons.download_rounded,
                                label: 'Downloads',
                                selected: _index == 2,
                                onTap: () => _selectTab(2),
                              ),
                              _NavItem(
                                icon: Icons.person_outline_rounded,
                                activeIcon: Icons.person_rounded,
                                label: 'Profile',
                                selected: _index == 3,
                                onTap: () => _selectTab(3),
                              ),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ),
      ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scene = context.scene;
    final color = selected ? scene.cinemaRed : scene.inkMuted;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(selected ? activeIcon : icon, color: color, size: 23),
            const SizedBox(height: 3),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              style: TextStyle(
                fontSize: 10,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
