import 'package:flutter/material.dart';

/// SCENE design system color tokens (PRD Section 8.1).
/// No purple gradients or generic dashboard accents.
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

/// SCENE spacing & radius tokens (PRD Section 8.3).
abstract final class SceneDimens {
  static const double screenPadding = 20;
  static const double sectionGap = 28;
  static const double rowGap = 12;

  static const double radiusPoster = 12;
  static const double radiusButton = 14;
  static const double radiusSheetTop = 24;
  static const double minTouchTarget = 48;
}
