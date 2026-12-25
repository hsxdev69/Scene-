import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/bridge/scene_bridge_client.dart';
import 'scene_tokens.dart';

ThemeData buildSceneTheme([ScenePalette palette = ScenePalette.warmNoir]) {
  final base = palette.isDark
      ? ThemeData.dark(useMaterial3: true)
      : ThemeData.light(useMaterial3: true);

  final serifDisplay = TextStyle(
    fontFamily: 'serif',
    color: palette.ink,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.4,
  );

  final bodyTheme = base.textTheme.apply(
    bodyColor: palette.ink,
    displayColor: palette.ink,
  );

  return base.copyWith(
    scaffoldBackgroundColor: palette.paper,
    extensions: [palette],
    colorScheme: ColorScheme(
      brightness: palette.isDark ? Brightness.dark : Brightness.light,
      primary: palette.cinemaRed,
      onPrimary: palette.onAccent,
      secondary: palette.secondaryAccent,
      onSecondary: Colors.white,
      error: palette.secondaryAccent,
      onError: Colors.white,
      surface: palette.paperRaised,
      onSurface: palette.ink,
    ),
    dividerColor: palette.hairline,
    textTheme: bodyTheme.copyWith(
      displayLarge: serifDisplay.copyWith(fontSize: 34, height: 38 / 34),
      displayMedium: serifDisplay.copyWith(fontSize: 28, height: 32 / 28),
      headlineSmall: serifDisplay.copyWith(fontSize: 24, height: 28 / 24),
      titleLarge: serifDisplay.copyWith(fontSize: 20, height: 24 / 20),
      titleMedium: serifDisplay.copyWith(fontSize: 16, height: 20 / 16),
      bodyLarge: bodyTheme.bodyLarge?.copyWith(
        fontSize: 15,
        height: 21 / 15,
        color: palette.ink,
      ),
      bodyMedium: bodyTheme.bodyMedium?.copyWith(
        fontSize: 14,
        height: 20 / 14,
        color: palette.inkMuted,
      ),
      bodySmall: bodyTheme.bodySmall?.copyWith(
        fontSize: 13,
        height: 17 / 13,
        color: palette.inkMuted,
      ),
      labelSmall: bodyTheme.labelSmall?.copyWith(
        fontSize: 11,
        height: 14 / 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 2.2,
        color: palette.inkMuted,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: palette.cinemaRed,
        foregroundColor: palette.onAccent,
        minimumSize: const Size(0, 52),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: palette.ink,
        side: BorderSide(color: palette.hairline, width: 1.2),
        minimumSize: const Size(0, 52),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
  );
}

class AppearanceNotifier extends StateNotifier<SceneAppearance> {
  AppearanceNotifier(this._bridge) : super(SceneAppearance.warmNoir) {
    _load();
  }

  final SceneBridgeClient _bridge;
  static const _cacheKey = 'scene_appearance_v2';

  Future<void> _load() async {
    try {
      final raw = await _bridge.readCache(_cacheKey);
      if (raw == 'cream') {
        state = SceneAppearance.cream;
      } else if (raw == 'teal') {
        state = SceneAppearance.teal;
      } else if (raw == 'warmNoir') {
        state = SceneAppearance.warmNoir;
      }
    } catch (_) {}
  }

  Future<void> setAppearance(SceneAppearance mode) async {
    state = mode;
    try {
      await _bridge.writeCache(_cacheKey, mode.name);
    } catch (_) {}
  }
}

final appearanceProvider =
    StateNotifierProvider<AppearanceNotifier, SceneAppearance>(
  (ref) => AppearanceNotifier(ref.watch(sceneBridgeClientProvider)),
);
