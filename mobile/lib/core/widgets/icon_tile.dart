import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import 'duotone_icon.dart';

/// Ikon di kotak lembut, dipakai di awal kartu dan daftar.
class IconTile extends StatelessWidget {
  const IconTile(this.icon, {super.key, this.background});

  /// Ikon di atas krem.
  const IconTile.gold(this.icon, {super.key}) : background = AppColors.cream;

  final IconData icon;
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
      child: DuotoneIcon(icon, size: 24),
    );
  }
}
