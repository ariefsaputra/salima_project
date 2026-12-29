import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../prayer/presentation/widgets/prayer_location_notice.dart';
import 'widgets/home_header.dart';
import 'widgets/last_read_card.dart';
import 'widgets/prayer_time_section.dart';
import 'widgets/quick_access_grid.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  /// Bagian kartu salat yang menindih header.
  static const _overlap = 44.0;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Header hijau sampai ke balik status bar.
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: const SingleChildScrollView(
          padding: EdgeInsets.only(bottom: 24),
          child: Column(
            children: [
              Stack(
                children: [
                  Positioned.fill(
                    bottom: _overlap,
                    child: HomeHeaderBackground(),
                  ),
                  Column(
                    children: [
                      HomeHeader(),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16),
                        child: PrayerTimeSection(),
                      ),
                    ],
                  ),
                ],
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: PrayerLocationNotice(),
              ),
              SizedBox(height: 24),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: QuickAccessGrid(),
              ),
              SizedBox(height: 24),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: LastReadCard(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
