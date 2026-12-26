import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/scene_theme.dart';
import '../../app/theme/scene_tokens.dart';
import '../../data/catalogue/catalogue_repository.dart';
import '../../shared/widgets/scene_components.dart';
import '../login/login_screen.dart';
import '../my_shelf/my_shelf_screen.dart';

class ProfileSettingsScreen extends ConsumerWidget {
  const ProfileSettingsScreen({super.key});

  Future<void> _editProfile(
    BuildContext context,
    WidgetRef ref,
    UserProfile profile,
  ) async {
    final nameCtrl = TextEditingController(text: profile.name);
    final emailCtrl = TextEditingController(text: profile.email);
    final scene = context.scene;

    try {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: scene.paperRaised,
          title: Text(
            'Edit Profile',
            style: TextStyle(fontFamily: 'serif', color: scene.ink),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(
                controller: nameCtrl,
                style: TextStyle(color: scene.ink),
                decoration: InputDecoration(
                  labelText: 'Name',
                  labelStyle: TextStyle(color: scene.inkMuted),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: emailCtrl,
                style: TextStyle(color: scene.ink),
                decoration: InputDecoration(
                  labelText: 'Email',
                  labelStyle: TextStyle(color: scene.inkMuted),
                ),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text('Cancel', style: TextStyle(color: scene.inkMuted)),
            ),
            TextButton(
              onPressed: () {
                final nextName = nameCtrl.text.trim();
                final nextEmail = emailCtrl.text.trim();
                ref.read(userProfileProvider.notifier).state = UserProfile(
                  name: nextName.isNotEmpty ? nextName : profile.name,
                  email: nextEmail.isNotEmpty ? nextEmail : profile.email,
                  isGuest: false,
                );
                Navigator.of(ctx).pop();
              },
              child: Text('Save', style: TextStyle(color: scene.cinemaRed)),
            ),
          ],
        ),
      );
    } finally {
      nameCtrl.dispose();
      emailCtrl.dispose();
    }
  }

  Future<void> _pickAvatar(BuildContext context, WidgetRef ref) async {
    final scene = context.scene;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: scene.paperRaised,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(SceneDimens.radiusSheetTop),
        ),
      ),
      builder: (ctx) => Consumer(
        builder: (ctx, modalRef, _) {
          final currentId = modalRef.watch(selectedAvatarIdProvider);
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Choose Avatar',
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: scene.ink,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Pick your PanFlix panda.',
                  style: TextStyle(fontSize: 13, color: scene.inkMuted),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 14,
                  runSpacing: 14,
                  alignment: WrapAlignment.start,
                  children: kPanFlixAvatars.map((av) {
                    final selected = av.id == currentId;
                    return GestureDetector(
                      onTap: () {
                        modalRef
                            .read(selectedAvatarIdProvider.notifier)
                            .selectAvatar(av.id);
                        Navigator.of(ctx).pop();
                      },
                      child: SizedBox(
                        width: 64,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Container(
                              width: 60,
                              height: 60,
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: selected
                                      ? scene.cinemaRed
                                      : scene.hairline,
                                  width: selected ? 2.5 : 1.2,
                                ),
                              ),
                              child: ClipOval(
                                child: Image.asset(
                                  av.assetPath,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              av.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: selected ? scene.cinemaRed : scene.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _pickAppearance(BuildContext context, WidgetRef ref) async {
    final current = ref.read(appearanceProvider);
    final scene = context.scene;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: scene.paperRaised,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(SceneDimens.radiusSheetTop),
        ),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Appearance',
              style: TextStyle(
                fontFamily: 'serif',
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: scene.ink,
              ),
            ),
            const SizedBox(height: 14),
            _AppearanceOption(
              title: 'Warm Noir',
              subtitle: 'Espresso cinema & projector amber',
              swatch: const Color(0xFF120E0B),
              accent: const Color(0xFFF5A623),
              selected: current == SceneAppearance.warmNoir,
              onTap: () {
                ref
                    .read(appearanceProvider.notifier)
                    .setAppearance(SceneAppearance.warmNoir);
                Navigator.of(ctx).pop();
              },
            ),
            const SizedBox(height: 10),
            _AppearanceOption(
              title: 'Cream Paper',
              subtitle: 'Warm editorial VHS shelf',
              swatch: const Color(0xFFF4EDE1),
              accent: const Color(0xFFC1272D),
              selected: current == SceneAppearance.cream,
              onTap: () {
                ref
                    .read(appearanceProvider.notifier)
                    .setAppearance(SceneAppearance.cream);
                Navigator.of(ctx).pop();
              },
            ),
            const SizedBox(height: 10),
            _AppearanceOption(
              title: 'Dark Teal',
              subtitle: 'Deep midnight screening room',
              swatch: const Color(0xFF06231F),
              accent: const Color(0xFFFF5A4E),
              selected: current == SceneAppearance.teal,
              onTap: () {
                ref
                    .read(appearanceProvider.notifier)
                    .setAppearance(SceneAppearance.teal);
                Navigator.of(ctx).pop();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickOption(
    BuildContext context, {
    required String title,
    required List<String> options,
    required String current,
    required ValueChanged<String> onSelected,
  }) async {
    final scene = context.scene;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: scene.paperRaised,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(SceneDimens.radiusSheetTop),
        ),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              style: TextStyle(
                fontFamily: 'serif',
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: scene.ink,
              ),
            ),
            const SizedBox(height: 10),
            ...options.map(
              (opt) => ListTile(
                title: Text(opt, style: TextStyle(color: scene.ink)),
                trailing: opt == current
                    ? Icon(Icons.check_rounded, color: scene.cinemaRed)
                    : null,
                onTap: () {
                  onSelected(opt);
                  Navigator.of(ctx).pop();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scene = context.scene;
    final profile = ref.watch(userProfileProvider);
    final appearance = ref.watch(appearanceProvider);
    final savedCount = ref.watch(myListProvider).length;
    final watchedCount = ref.watch(watchedListProvider).length;
    final journalCount = ref.watch(journalProvider).length;
    final quality = ref.watch(playbackQualityProvider);
    final subtitles = ref.watch(subtitlePrefProvider);
    final audioLang = ref.watch(preferredAudioLanguageProvider);
    final notifications = ref.watch(notificationsEnabledProvider);
    final avatarId = ref.watch(selectedAvatarIdProvider);
    final avatar = panFlixAvatarById(avatarId);

    return Scaffold(
      backgroundColor: scene.paper,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
          children: <Widget>[
            Row(
              children: <Widget>[
                Text(
                  'Profile',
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
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: scene.paperRaised,
                borderRadius: BorderRadius.circular(SceneDimens.radiusCard),
                border: Border.all(color: scene.hairline),
                boxShadow: const [SceneDimens.warmShadow],
              ),
              child: Row(
                children: <Widget>[
                  GestureDetector(
                    onTap: () => _pickAvatar(context, ref),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: scene.paper,
                            border: Border.all(color: scene.cinemaRed, width: 2),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Image.asset(
                            avatar.assetPath,
                            fit: BoxFit.cover,
                          ),
                        ),
                        Positioned(
                          right: -2,
                          bottom: -2,
                          child: Container(
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(
                              color: scene.cinemaRed,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: scene.paperRaised,
                                width: 1.5,
                              ),
                            ),
                            child: Icon(
                              Icons.edit_rounded,
                              size: 11,
                              color: scene.onAccent,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          profile.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'serif',
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: scene.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          profile.email,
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
                  TextButton(
                    onPressed: () => _editProfile(context, ref, profile),
                    child: Text(
                      'Edit',
                      style: TextStyle(
                        color: scene.cinemaRed,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            InkWell(
              borderRadius: BorderRadius.circular(SceneDimens.radiusCard),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const MyShelfScreen(),
                  ),
                );
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                decoration: BoxDecoration(
                  color: scene.paperRaised,
                  borderRadius: BorderRadius.circular(SceneDimens.radiusCard),
                  border: Border.all(color: scene.hairline),
                  boxShadow: const [SceneDimens.warmShadow],
                ),
                child: Row(
                  children: <Widget>[
                    _ProfileStat(value: '$savedCount', label: 'Saved'),
                    _ProfileStat(value: '$watchedCount', label: 'Watched'),
                    _ProfileStat(value: '$journalCount', label: 'Journal'),
                    Icon(Icons.chevron_right_rounded, color: scene.cinemaRed),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),
            Text(
              'Settings',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(
                color: scene.paperRaised,
                borderRadius: BorderRadius.circular(SceneDimens.radiusCard),
                border: Border.all(color: scene.hairline),
                boxShadow: const [SceneDimens.warmShadow],
              ),
              child: Column(
                children: <Widget>[
                  SettingsRow(
                    icon: Icons.palette_outlined,
                    iconBg: scene.paper,
                    iconColor: scene.cinemaRed,
                    title: 'Appearance',
                    subtitle: switch (appearance) {
                      SceneAppearance.warmNoir => 'Warm Noir',
                      SceneAppearance.cream => 'Cream Paper',
                      SceneAppearance.teal => 'Dark Teal',
                    },
                    onTap: () => _pickAppearance(context, ref),
                  ),
                  Divider(height: 1, indent: 66, color: scene.hairline),
                  SettingsRow(
                    icon: Icons.high_quality_outlined,
                    iconBg: scene.paper,
                    iconColor: scene.ink,
                    title: 'Playback quality',
                    subtitle: quality,
                    onTap: () => _pickOption(
                      context,
                      title: 'Playback quality',
                      options: const <String>['Auto', '1080p', '720p'],
                      current: quality,
                      onSelected: (v) =>
                          ref.read(playbackQualityProvider.notifier).state = v,
                    ),
                  ),
                  Divider(height: 1, indent: 66, color: scene.hairline),
                  SettingsRow(
                    icon: Icons.translate_rounded,
                    iconBg: scene.paper,
                    iconColor: scene.cinemaRed,
                    title: 'Preferred audio language',
                    subtitle: audioLang,
                    onTap: () => _pickOption(
                      context,
                      title: 'Preferred audio language',
                      options: const <String>['Hindi', 'English', 'Auto'],
                      current: audioLang,
                      onSelected: (v) => ref
                          .read(preferredAudioLanguageProvider.notifier)
                          .state = v,
                    ),
                  ),
                  Divider(height: 1, indent: 66, color: scene.hairline),
                  SettingsRow(
                    icon: Icons.subtitles_outlined,
                    iconBg: scene.paper,
                    iconColor: scene.ink,
                    title: 'Subtitles',
                    subtitle: subtitles,
                    onTap: () => _pickOption(
                      context,
                      title: 'Subtitles',
                      options: const <String>['English', 'Auto', 'Off'],
                      current: subtitles,
                      onSelected: (v) =>
                          ref.read(subtitlePrefProvider.notifier).state = v,
                    ),
                  ),
                  Divider(height: 1, indent: 66, color: scene.hairline),
                  SettingsRow(
                    icon: Icons.notifications_none_rounded,
                    iconBg: scene.paper,
                    iconColor: scene.ink,
                    title: 'Notifications',
                    trailing: SceneSquashSwitch(
                      value: notifications,
                      onChanged: (v) => ref
                          .read(notificationsEnabledProvider.notifier)
                          .state = v,
                    ),
                  ),
                  Divider(height: 1, indent: 66, color: scene.hairline),
                  SettingsRow(
                    icon: Icons.cleaning_services_outlined,
                    iconBg: scene.paper,
                    iconColor: scene.ink,
                    title: 'Storage & cache',
                    subtitle: 'Clear image cache',
                    onTap: () {
                      PaintingBinding.instance.imageCache.clear();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Image cache cleared')),
                      );
                    },
                  ),
                  Divider(height: 1, indent: 66, color: scene.hairline),
                  SettingsRow(
                    icon: Icons.info_outline_rounded,
                    iconBg: scene.paper,
                    iconColor: scene.ink,
                    title: 'About PanFlix',
                    subtitle: 'v2.0',
                    onTap: () {
                      showAboutDialog(
                        context: context,
                        applicationName: 'PanFlix',
                        applicationVersion: '2.0.0',
                        children: const <Widget>[
                          Text('Editorial cinema & VHS shelf.'),
                        ],
                      );
                    },
                  ),
                  Divider(height: 1, indent: 66, color: scene.hairline),
                  SettingsRow(
                    icon: Icons.logout_rounded,
                    iconBg: scene.paper,
                    iconColor:
                        profile.isGuest ? scene.ink : scene.cinemaRed,
                    title: profile.isGuest ? 'Sign in' : 'Sign out',
                    titleColor:
                        profile.isGuest ? scene.ink : scene.cinemaRed,
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const LoginScreen(),
                        ),
                      );
                    },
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

class _ProfileStat extends StatelessWidget {
  const _ProfileStat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scene = context.scene;
    return Expanded(
      child: Column(
        children: <Widget>[
          Text(
            value,
            style: TextStyle(
              fontFamily: 'serif',
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: scene.ink,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(fontSize: 11, color: scene.inkMuted),
          ),
        ],
      ),
    );
  }
}

class _AppearanceOption extends StatelessWidget {
  const _AppearanceOption({
    required this.title,
    required this.subtitle,
    required this.swatch,
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final Color swatch;
  final Color accent;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scene = context.scene;
    return InkWell(
      borderRadius: BorderRadius.circular(SceneDimens.radiusCard),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: scene.paper,
          borderRadius: BorderRadius.circular(SceneDimens.radiusCard),
          border: Border.all(
            color: selected ? scene.cinemaRed : scene.hairline,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: swatch,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: scene.hairline),
              ),
              alignment: Alignment.bottomRight,
              padding: const EdgeInsets.all(4),
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: scene.ink,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 12, color: scene.inkMuted),
                  ),
                ],
              ),
            ),
            if (selected)
              Icon(Icons.check_circle_rounded, color: scene.cinemaRed),
          ],
        ),
      ),
    );
  }
}
