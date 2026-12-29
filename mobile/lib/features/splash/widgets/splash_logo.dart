import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';

class SplashLogo extends StatelessWidget {
  const SplashLogo({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          'assets/images/salima_symbol.png',
          height: 112,
          excludeFromSemantics: true,
        ),
        const SizedBox(height: 14),
        const Text(
          'Salima',
          style: TextStyle(
            fontFamily: AppTypography.headingFont,
            fontSize: 44,
            height: 1.1,
            fontWeight: FontWeight.w700,
            color: AppColors.forestGreen,
            letterSpacing: -1,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Teman Baik dalam Kehidupan Muslim',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}
