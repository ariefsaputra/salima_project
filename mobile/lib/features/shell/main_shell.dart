import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../home/presentation/home_screen.dart';
import '../knowledge/knowledge_screen.dart';
import '../profile/profile_screen.dart';
import '../quran/presentation/screens/surah_list_screen.dart';
import '../quran/presentation/widgets/quran_audio_bar.dart';
import '../worship/worship_screen.dart';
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
    MainTab.worship => const WorshipScreen(),
    MainTab.knowledge => const KnowledgeScreen(),
    MainTab.profile => const ProfileScreen(),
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
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Murottal tetap bisa dihentikan setelah mushaf ditutup.
            const QuranAudioBar(atScreenBottom: false),
            NavigationBar(
              selectedIndex: current.index,
              onDestinationSelected: (index) =>
                  tabs.open(MainTab.values[index]),
              destinations: [
                for (final tab in MainTab.values)
                  NavigationDestination(
                    icon: Icon(tab.icon),
                    selectedIcon: Icon(tab.selectedIcon),
                    label: tab.label,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
