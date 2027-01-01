import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Pilihan berbentuk pil, untuk beberapa pilihan pendek berjajar.
class ChoicePill extends StatelessWidget {
  const ChoicePill({
    super.key,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ChoiceChip(
    label: Text(label),
    selected: isSelected,
    showCheckmark: false,
    onSelected: (_) => onTap(),
    shape: const StadiumBorder(),
    backgroundColor: AppColors.surface,
    selectedColor: const Color(0xFFE1EAE0),
    side: BorderSide(color: isSelected ? AppColors.sage : AppColors.border),
    labelStyle: TextStyle(
      fontSize: 13,
      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
      color: isSelected ? AppColors.forestGreen : AppColors.textPrimary,
    ),
  );
}
