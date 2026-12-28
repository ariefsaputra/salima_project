import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';

class SplashLogo extends StatelessWidget {
  const SplashLogo({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          'assets/images/salima_symbol.png',
          width: 116,
          height: 116,
          fit: BoxFit.contain,
        ),

        const SizedBox(height: 8),

        const Text(
          'salima',
          style: TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 42,
            fontWeight: FontWeight.w700,
            color: AppColors.forestGreen,
            letterSpacing: -1.5,
          ),
        ),

        const SizedBox(height: 8),

        const Text(
          'TEMAN BAIK DALAM KEHIDUPAN MUSLIM',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 10,
            fontWeight: FontWeight.w500,
            letterSpacing: 2,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}