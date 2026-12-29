import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';

class KnowledgeScreen extends StatelessWidget {
  const KnowledgeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Ilmu')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(
            children: [
              const CircleAvatar(
                radius: 44,
                backgroundColor: AppColors.cream,
                child: Icon(
                  AppIcons.graduationCap,
                  size: 44,
                  color: AppColors.warning,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Ilmu belum tersedia',
                textAlign: TextAlign.center,
                style: text.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                'Artikel keislaman akan tampil di sini setelah siap.',
                textAlign: TextAlign.center,
                style: text.bodyMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
