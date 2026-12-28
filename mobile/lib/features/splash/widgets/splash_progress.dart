import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';

class SplashProgress extends StatelessWidget {
  final double progress;

  const SplashProgress({
    super.key,
    required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 7,
            backgroundColor: AppColors.border,
            valueColor: const AlwaysStoppedAnimation(
              AppColors.forestGreen,
            ),
          ),
        ),

        const SizedBox(height: 18),

        const Text(
          'Mempersiapkan pengalaman terbaik...',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 12,
            letterSpacing: 0.8,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}