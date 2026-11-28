import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

/// Dark winter theme. Fonts are bundled so they work offline.
abstract final class AppTheme {
  static const bodyFont = 'Inter';
  static const displayFont = 'SpaceGrotesk';

  /// Minimum tap target, usable with gloves (docs/ONTWERP.md).
  static const minTapTarget = 44.0;
  static const largeTapTarget = 56.0;

  static ThemeData dark() {
    const scheme = ColorScheme.dark(
      primary: AppColors.accent,
      onPrimary: AppColors.background,
      secondary: AppColors.accentOnMap,
      surface: AppColors.surface,
      onSurface: AppColors.text,
      surfaceContainerHighest: AppColors.surface2,
      outline: AppColors.border,
      error: AppColors.recording,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.background,
      fontFamily: bodyFont,
    );

    TextStyle? display(TextStyle? s) =>
        s?.copyWith(fontFamily: displayFont, color: AppColors.text);

    final text = base.textTheme;
    return base.copyWith(
      textTheme: text.copyWith(
        displayLarge: display(text.displayLarge),
        displayMedium: display(text.displayMedium),
        displaySmall: display(text.displaySmall),
        headlineLarge: display(text.headlineLarge),
        headlineMedium: display(text.headlineMedium),
        headlineSmall: display(text.headlineSmall),
        titleLarge: display(text.titleLarge),
        bodyMedium: text.bodyMedium?.copyWith(color: AppColors.textSoft),
        bodySmall: text.bodySmall?.copyWith(color: AppColors.textQuiet),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(minTapTarget, largeTapTarget),
          backgroundColor: AppColors.accent,
          foregroundColor: AppColors.background,
          textStyle: const TextStyle(
            fontFamily: displayFont,
            fontWeight: FontWeight.w600,
            fontSize: 17,
          ),
        ),
      ),
      cardTheme: const CardThemeData(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
          side: BorderSide(color: AppColors.border),
        ),
      ),
      dividerColor: AppColors.border,
    );
  }
}
