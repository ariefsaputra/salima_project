import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../about/about_screen.dart';
import '../home/presentation/home_screen.dart';
import '../prayer/presentation/screens/prayer_schedule_screen.dart';
import '../quran/presentation/screens/bookmark_list_screen.dart';
import '../quran/presentation/screens/surah_list_screen.dart';
import 'main_tab.dart';

/// Kerangka aplikasi dengan menu bawah.
class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  /// Tab baru dibangun saat pertama dibuka, lalu dipertahankan.
  final _opened = <MainTab>{};

  static Widget _screen(MainTab tab) => switch (tab) {
    MainTab.home => const HomeScreen(),
    MainTab.quran => const SurahListScreen(),
    MainTab.prayer => const PrayerScheduleScreen(),
    MainTab.bookmarks => const BookmarkListScreen(),
    MainTab.about => const AboutScreen(),
  };

  @override
  Widget build(BuildContext context) {
    final current = ref.watch(mainTabProvider);
    final tabs = ref.read(mainTabProvider.notifier);
    _opened.add(current);

    return PopScope(
      // Tombol kembali Android menuju Beranda dulu, baru keluar.
      canPop: current == MainTab.home,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) tabs.open(MainTab.home);
      },
      child: Scaffold(
        body: IndexedStack(
          index: current.index,
          children: [
            for (final tab in MainTab.values)
              _opened.contains(tab)
                  ? TickerMode(enabled: tab == current, child: _screen(tab))
                  : const SizedBox.shrink(),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: current.index,
          onDestinationSelected: (index) => tabs.open(MainTab.values[index]),
          destinations: [
            for (final tab in MainTab.values)
              NavigationDestination(
                icon: Icon(tab.icon),
                selectedIcon: Icon(tab.selectedIcon),
                label: tab.label,
              ),
          ],
        ),
      ),
    );
  }
}
