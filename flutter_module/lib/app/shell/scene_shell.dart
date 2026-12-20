import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/browse/browse_screen.dart';
import '../../features/downloads/downloads_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/settings/profile_settings_screen.dart';
import '../../shared/widgets/log_sheet.dart';
import '../theme/scene_tokens.dart';

class SceneShell extends ConsumerStatefulWidget {
  const SceneShell({super.key, this.initialIndex = 0});

  final int initialIndex;

  @override
  ConsumerState<SceneShell> createState() => _SceneShellState();
}

class _SceneShellState extends ConsumerState<SceneShell> {
  late int _index;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, 3);
  }

  static const List<Widget> _pages = <Widget>[
    HomeScreen(),
    BrowseScreen(),
    DownloadsScreen(),
    ProfileSettingsScreen(),
  ];

  void _selectTab(int idx) {
    if (_index == idx) return;
    setState(() => _index = idx);
  }

  void _openLogSheet() {
    final scene = context.scene;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: scene.paperRaised,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(SceneDimens.radiusSheetTop),
        ),
      ),
      builder: (_) => const LogSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scene = context.scene;
    return Scaffold(
      backgroundColor: scene.paper,
      body: IndexedStack(
        index: _index,
        children: _pages,
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: scene.paperRaised,
          border: Border(top: BorderSide(color: scene.hairline)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 64,
            child: Row(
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
                      color: scene.cinemaRed,
                      shape: const CircleBorder(),
                      elevation: 3,
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: _openLogSheet,
                        child: const SizedBox(
                          width: 44,
                          height: 44,
                          child: Icon(
                            Icons.add_rounded,
                            color: Colors.white,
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
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
