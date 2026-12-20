import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'scene_tokens.dart';

ThemeData buildSceneTheme() {
  final base = ThemeData.dark(useMaterial3: true);
  final displayStyle = GoogleFonts.archivoBlack(
    color: SceneColors.cream,
    letterSpacing: -0.5,
  );
  final bodyTheme = GoogleFonts.interTextTheme(base.textTheme).apply(
    bodyColor: SceneColors.cream,
    displayColor: SceneColors.cream,
  );

  return base.copyWith(
    scaffoldBackgroundColor: SceneColors.bg,
    colorScheme: const ColorScheme.dark(
      surface: SceneColors.surface,
      primary: SceneColors.butter,
      onPrimary: SceneColors.bg,
      secondary: SceneColors.coral,
      onSecondary: SceneColors.bg,
      error: SceneColors.danger,
      onError: SceneColors.cream,
      onSurface: SceneColors.cream,
    ),
    textTheme: bodyTheme.copyWith(
      displayLarge: displayStyle.copyWith(fontSize: 44, height: 0.96),
      displayMedium: displayStyle.copyWith(fontSize: 32, height: 1.05),
      titleLarge: bodyTheme.titleLarge?.copyWith(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: SceneColors.cream,
      ),
      bodyLarge: bodyTheme.bodyLarge?.copyWith(
        fontSize: 16,
        color: SceneColors.cream,
      ),
      bodyMedium: bodyTheme.bodyMedium?.copyWith(
        fontSize: 15,
        color: SceneColors.creamMuted,
      ),
      bodySmall: bodyTheme.bodySmall?.copyWith(
        fontSize: 13,
        color: SceneColors.creamMuted,
      ),
      labelSmall: bodyTheme.labelSmall?.copyWith(
        fontSize: 12,
        color: SceneColors.creamMuted,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: SceneColors.butter,
        foregroundColor: SceneColors.bg,
        minimumSize: const Size(double.infinity, 52),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(SceneDimens.radiusButton),
        ),
        textStyle: GoogleFonts.inter(
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: SceneColors.cream,
        side: const BorderSide(color: SceneColors.surfaceRaised, width: 1.5),
        minimumSize: const Size(double.infinity, 52),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(SceneDimens.radiusButton),
        ),
      ),
    ),
  );
}
