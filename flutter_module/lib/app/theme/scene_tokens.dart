import 'package:flutter/material.dart';

/// Design tokens for SCENE — Cream VHS Shelf (primary) & Dark Teal (secondary).
enum SceneAppearance { cream, teal }

@immutable
class ScenePalette extends ThemeExtension<ScenePalette> {
  const ScenePalette({
    required this.paper,
    required this.paperRaised,
    required this.ink,
    required this.inkMuted,
    required this.hairline,
    required this.cinemaRed,
    required this.redPressed,
    required this.shelfWoodLight,
    required this.shelfWoodDark,
    required this.success,
    required this.isDark,
  });

  final Color paper;
  final Color paperRaised;
  final Color ink;
  final Color inkMuted;
  final Color hairline;
  final Color cinemaRed;
  final Color redPressed;
  final Color shelfWoodLight;
  final Color shelfWoodDark;
  final Color success;
  final bool isDark;

  static const cream = ScenePalette(
    paper: Color(0xFFF4EDE1),
    paperRaised: Color(0xFFFBF7EE),
    ink: Color(0xFF17130E),
    inkMuted: Color(0xFF6E6455),
    hairline: Color(0xFFE3D8C4),
    cinemaRed: Color(0xFFC1272D),
    redPressed: Color(0xFF9E1F24),
    shelfWoodLight: Color(0xFFC89B6A),
    shelfWoodDark: Color(0xFFA97C4F),
    success: Color(0xFF2E7D4F),
    isDark: false,
  );

  static const teal = ScenePalette(
    paper: Color(0xFF06231F),
    paperRaised: Color(0xFF0B322C),
    ink: Color(0xFFEAF6F0),
    inkMuted: Color(0xFF9DB8AE),
    hairline: Color(0xFF174941),
    cinemaRed: Color(0xFFFF5A4E),
    redPressed: Color(0xFFD94439),
    shelfWoodLight: Color(0xFF6E533B),
    shelfWoodDark: Color(0xFF4B3726),
    success: Color(0xFF4EA874),
    isDark: true,
  );

  @override
  ScenePalette copyWith({
    Color? paper,
    Color? paperRaised,
    Color? ink,
    Color? inkMuted,
    Color? hairline,
    Color? cinemaRed,
    Color? redPressed,
    Color? shelfWoodLight,
    Color? shelfWoodDark,
    Color? success,
    bool? isDark,
  }) {
    return ScenePalette(
      paper: paper ?? this.paper,
      paperRaised: paperRaised ?? this.paperRaised,
      ink: ink ?? this.ink,
      inkMuted: inkMuted ?? this.inkMuted,
      hairline: hairline ?? this.hairline,
      cinemaRed: cinemaRed ?? this.cinemaRed,
      redPressed: redPressed ?? this.redPressed,
      shelfWoodLight: shelfWoodLight ?? this.shelfWoodLight,
      shelfWoodDark: shelfWoodDark ?? this.shelfWoodDark,
      success: success ?? this.success,
      isDark: isDark ?? this.isDark,
    );
  }

  @override
  ScenePalette lerp(covariant ThemeExtension<ScenePalette>? other, double t) {
    if (other is! ScenePalette) return this;
    return ScenePalette(
      paper: Color.lerp(paper, other.paper, t)!,
      paperRaised: Color.lerp(paperRaised, other.paperRaised, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t)!,
      hairline: Color.lerp(hairline, other.hairline, t)!,
      cinemaRed: Color.lerp(cinemaRed, other.cinemaRed, t)!,
      redPressed: Color.lerp(redPressed, other.redPressed, t)!,
      shelfWoodLight: Color.lerp(shelfWoodLight, other.shelfWoodLight, t)!,
      shelfWoodDark: Color.lerp(shelfWoodDark, other.shelfWoodDark, t)!,
      success: Color.lerp(success, other.success, t)!,
      isDark: t < 0.5 ? isDark : other.isDark,
    );
  }
}

extension SceneThemeContext on BuildContext {
  ScenePalette get scene =>
      Theme.of(this).extension<ScenePalette>() ?? ScenePalette.cream;
}

/// Legacy splash tokens preserved for existing animated 35mm splash screen.
abstract final class SceneColors {
  static const Color bg = Color(0xFF14100C);
  static const Color surface = Color(0xFF1E1812);
  static const Color surfaceRaised = Color(0xFF2A211A);
  static const Color cream = Color(0xFFF5EBDD);
  static const Color creamMuted = Color(0xFFC9BBA6);
  static const Color butter = Color(0xFFF2C14E);
  static const Color coral = Color(0xFFFF6B4A);
  static const Color success = Color(0xFF7FB069);
  static const Color danger = Color(0xFFE4572E);
}

abstract final class SceneDimens {
  static const double screenPadding = 20;
  static const double sectionGap = 28;
  static const double cardGap = 12;
  static const double rowGap = 12;

  static const double radiusCard = 16;
  static const double radiusPoster = 12;
  static const double radiusButton = 999;
  static const double radiusInput = 14;
  static const double radiusSheetTop = 24;
  static const double minTouchTarget = 48;

  static const BoxShadow warmShadow = BoxShadow(
    color: Color(0x1A17130E),
    blurRadius: 24,
    offset: Offset(0, 8),
  );
}
