import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';

class InitializationCard extends StatelessWidget {
  final int currentStep;

  const InitializationCard({
    super.key,
    required this.currentStep,
  });

  static const List<String> titles = [
    'Memuat konfigurasi',
    'Menyiapkan aplikasi',
    'Memeriksa data lokal',
    'Hampir selesai',
  ];

  static const List<String> descriptions = [
    'Konfigurasi aplikasi siap',
    'Menyiapkan pengalaman Salima',
    'Memeriksa penyimpanan perangkat',
    'Menyiapkan halaman utama',
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(
          color: AppColors.border.withValues(alpha: 0.7),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.forestGreen.withValues(alpha: 0.04),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: List.generate(4, (index) {
          final isCompleted = index < currentStep;
          final isActive = index == currentStep;

          return _buildStep(
            index: index,
            isCompleted: isCompleted,
            isActive: isActive,
          );
        }),
      ),
    );
  }

  Widget _buildStep({
    required int index,
    required bool isCompleted,
    required bool isActive,
  }) {
    // final Color statusColor = isCompleted || isActive
    //     ? AppColors.forestGreen
    //     : AppColors.border;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 38,
            height: 38,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (isActive)
                  const SizedBox(
                    width: 34,
                    height: 34,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor: AlwaysStoppedAnimation(
                        AppColors.forestGreen,
                      ),
                    ),
                  ),

                if (isCompleted)
                  const Icon(
                    Icons.check_circle,
                    color: AppColors.forestGreen,
                    size: 32,
                  ),

                if (!isCompleted && !isActive)
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.border,
                        width: 2,
                      ),
                    ),
                  ),
              ],
            ),
          ),

          const SizedBox(width: 18),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titles[index],
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: isCompleted || isActive
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  descriptions[index],
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}