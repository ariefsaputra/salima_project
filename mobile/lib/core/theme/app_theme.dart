import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_icons.dart';
import 'app_palette.dart';
import 'app_radius.dart';
import 'app_typography.dart';

class AppTheme {
  AppTheme._();

  static ThemeData get light => _build(
    const ColorScheme.light(
      primary: AppColors.forestGreen,
      onPrimary: AppColors.surface,
      secondary: AppColors.sage,
      onSecondary: AppColors.textPrimary,
      tertiary: AppColors.softGold,
      onTertiary: AppColors.textPrimary,
      surface: AppColors.warmIvory,
      onSurface: AppColors.textPrimary,
      error: AppColors.error,
      onError: AppColors.surface,
    ),
    AppPalette.light,
  );

  /// Belum dipasang: pilihannya akan ada di Pengaturan. Baru layar Pencarian
  /// Ayat yang seluruh warnanya mengikuti tema.
  static ThemeData get dark => _build(
    const ColorScheme.dark(
      primary: Color(0xFF6BE5A6),
      onPrimary: Color(0xFF03231D),
      secondary: AppColors.sage,
      onSecondary: Color(0xFF03231D),
      tertiary: AppColors.softGold,
      onTertiary: Color(0xFF03231D),
      surface: Color(0xFF03231D),
      onSurface: Color(0xFFF2F7F4),
      error: Color(0xFFF2A5A0),
      onError: Color(0xFF03231D),
    ),
    AppPalette.dark,
  );

  static ThemeData _build(ColorScheme colorScheme, AppPalette palette) {
    final textTheme = AppTypography.textTheme.apply(
      bodyColor: colorScheme.onSurface,
      displayColor: colorScheme.onSurface,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: colorScheme.brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colorScheme.surface,
      fontFamily: AppTypography.bodyFont,
      textTheme: textTheme.copyWith(
        bodySmall: textTheme.bodySmall?.copyWith(color: palette.textSecondary),
      ),
      extensions: [palette],

      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: AppTypography.headingFont,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: colorScheme.onSurface,
        ),
      ),

      cardTheme: CardThemeData(
        color: palette.card,
        surfaceTintColor: Colors.transparent,
        elevation: 2,
        shadowColor: palette.shadow,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: palette.border, width: 0.5),
        ),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: colorScheme.primary,
          foregroundColor: colorScheme.onPrimary,
          elevation: 0,
          minimumSize: Size(double.infinity, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          textStyle: TextStyle(
            fontFamily: AppTypography.bodyFont,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.card,
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: palette.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: palette.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
        ),
      ),

      actionIconTheme: ActionIconThemeData(
        backButtonIconBuilder: (_) => Icon(AppIcons.arrowLeft),
      ),

      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: palette.card,
        surfaceTintColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        elevation: 8,
        shadowColor: colorScheme.primary.withValues(alpha: 0.3),
        height: 64,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 24,
            color: states.contains(WidgetState.selected)
                ? colorScheme.primary
                : palette.textSecondary,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontFamily: AppTypography.bodyFont,
            fontSize: 11,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? colorScheme.primary : palette.textSecondary,
          );
        }),
      ),

      dividerTheme: DividerThemeData(color: palette.border, thickness: 1),

      iconTheme: IconThemeData(color: palette.textSecondary, size: 24),
    );
  }
}
