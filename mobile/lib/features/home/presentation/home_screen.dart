
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';

import 'widgets/home_header.dart';
import 'widgets/prayer_time_section.dart';
import 'widgets/last_read_card.dart';
import 'widgets/quick_access_grid.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.warmIvory,

      body: SafeArea(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.xl,
              ),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  // Header
                  const HomeHeader(),

                  const SizedBox(height: 32),

                  // Prayer time section
                  const PrayerTimeSection(),

                  const SizedBox(height: 24),

                  // Last read section
                  const LastReadCard(),

                  const SizedBox(height: 24),

                  const QuickAccessGrid(),

                  const SizedBox(height: 32),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
