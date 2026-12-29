import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Warna yang berbeda antara tampilan terang dan gelap tetapi tidak punya
/// padanan di [ColorScheme].
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.card,
    required this.border,
    required this.textSecondary,
    required this.highlight,
    required this.shadow,
  });

  static const light = AppPalette(
    card: AppColors.surface,
    border: AppColors.border,
    textSecondary: AppColors.textSecondary,
    highlight: Color(0xFFFCE9A9),
    shadow: Color(0x38174E40),
  );

  static const dark = AppPalette(
    card: Color(0xFF0B3A31),
    border: Color(0xFF2B5A4E),
    textSecondary: Color(0xFFB3C8BF),
    highlight: Color(0xFF665A17),
    shadow: Colors.transparent,
  );

  final Color card;
  final Color border;
  final Color textSecondary;

  /// Latar kata yang cocok dengan pencarian.
  final Color highlight;
  final Color shadow;

  static AppPalette of(BuildContext context) =>
      Theme.of(context).extension<AppPalette>() ?? light;

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(AppPalette? other, double t) {
    if (other == null) return this;

    return AppPalette(
      card: Color.lerp(card, other.card, t)!,
      border: Color.lerp(border, other.border, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      highlight: Color.lerp(highlight, other.highlight, t)!,
      shadow: Color.lerp(shadow, other.shadow, t)!,
    );
  }
}
