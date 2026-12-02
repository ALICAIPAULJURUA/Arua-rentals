import 'package:flutter/material.dart';

import 'app_tokens.dart';

abstract final class AppTheme {
  static const primaryColor = Color(0xFF0F4C3A);
  static const secondaryColor = Color(0xFFD97706);
  static const tertiaryColor = Color(0xFF166534);
  static const backgroundColor = Color(0xFFF8FAFC);
  static const surfaceColor = Color(0xFFFFFFFF);
  static const borderColor = Color(0xFFE2E8F0);
  static const onSurfaceColor = Color(0xFF0F172A);
  static const errorColor = Color(0xFFDC2626);
  static const primaryTextColor = primaryColor;
  static const onPrimaryColor = surfaceColor;

  static ThemeData get light => _buildTheme(
    ColorScheme.fromSeed(
      seedColor: primaryColor,
      brightness: Brightness.light,
    ).copyWith(
      primary: primaryColor,
      onPrimary: onPrimaryColor,
      primaryContainer: primaryColor,
      onPrimaryContainer: onPrimaryColor,
      secondary: secondaryColor,
      onSecondary: surfaceColor,
      secondaryContainer: const Color(0xFFFEF3C7),
      onSecondaryContainer: const Color(0xFF92400E),
      tertiary: tertiaryColor,
      onTertiary: surfaceColor,
      tertiaryContainer: const Color(0xFFDCFCE7),
      onTertiaryContainer: tertiaryColor,
      error: errorColor,
      onError: surfaceColor,
      errorContainer: const Color(0xFFFEE2E2),
      onErrorContainer: const Color(0xFF991B1B),
      surface: surfaceColor,
      onSurface: onSurfaceColor,
      surfaceContainerLowest: surfaceColor,
      surfaceContainerLow: backgroundColor,
      surfaceContainer: const Color(0xFFF1F5F9),
      surfaceContainerHigh: borderColor,
      surfaceContainerHighest: const Color(0xFFCBD5E1),
      onSurfaceVariant: const Color(0xFF475569),
      outline: const Color(0xFF94A3B8),
      outlineVariant: borderColor,
    ),
  );

  static ThemeData _buildTheme(ColorScheme colorScheme) {
    final base = Typography.material2021().black.apply(
      fontFamily: 'PlusJakartaSans',
    );
    final textTheme = base.copyWith(
      displayLarge: base.displayLarge?.copyWith(fontFamily: 'SpaceGrotesk'),
      displayMedium: base.displayMedium?.copyWith(fontFamily: 'SpaceGrotesk'),
      displaySmall: base.displaySmall?.copyWith(fontFamily: 'SpaceGrotesk'),
      headlineLarge: base.headlineLarge?.copyWith(fontFamily: 'SpaceGrotesk'),
      headlineMedium: base.headlineMedium?.copyWith(
        fontFamily: 'SpaceGrotesk',
        fontWeight: FontWeight.w700,
      ),
      headlineSmall: base.headlineSmall?.copyWith(
        fontFamily: 'SpaceGrotesk',
        fontWeight: FontWeight.w700,
      ),
      titleLarge: base.titleLarge?.copyWith(
        fontFamily: 'SpaceGrotesk',
        fontWeight: FontWeight.w600,
      ),
      titleMedium: base.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      titleSmall: base.titleSmall?.copyWith(fontWeight: FontWeight.w600),
    );
    return ThemeData(
      colorScheme: colorScheme,
      scaffoldBackgroundColor: backgroundColor,
      canvasColor: backgroundColor,
      textTheme: textTheme,
      useMaterial3: true,
      visualDensity: VisualDensity.adaptivePlatformDensity,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceColor,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.compact),
          borderSide: const BorderSide(color: borderColor, width: 1.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.compact),
          borderSide: const BorderSide(color: borderColor, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.compact),
          borderSide: const BorderSide(color: primaryColor, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.compact),
          borderSide: const BorderSide(color: errorColor, width: 1.5),
        ),
      ),
      cardTheme: CardThemeData(
        color: surfaceColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          side: const BorderSide(color: borderColor),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          backgroundColor: primaryColor,
          foregroundColor: surfaceColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.compact),
          ),
          textStyle: textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          foregroundColor: onSurfaceColor,
          side: const BorderSide(color: borderColor, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.compact),
          ),
          textStyle: textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
