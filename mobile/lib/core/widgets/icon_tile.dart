import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_radius.dart';

/// Ikon di kotak lembut, dipakai di awal kartu dan daftar.
class IconTile extends StatelessWidget {
  const IconTile(
    this.icon, {
    super.key,
    this.color = AppColors.forestGreen,
    this.background,
  });

  /// Ikon emas di atas krem.
  const IconTile.gold(this.icon, {super.key})
    : color = AppColors.warning,
      background = AppColors.cream;

  final IconData icon;
  final Color color;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: background ?? AppColors.sage.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Icon(icon, color: color, size: 22),
    );
  }
}
