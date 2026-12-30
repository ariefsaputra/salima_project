import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../home/presentation/home_screen.dart';
import '../knowledge/knowledge_screen.dart';
import '../prayer/presentation/providers/prayer_reminder_provider.dart';
import '../profile/profile_screen.dart';
import '../quran/presentation/providers/recitation_download_provider.dart';
import '../quran/presentation/screens/surah_list_screen.dart';
import '../worship/worship_screen.dart';
import 'main_menu_bar.dart';
import 'main_tab.dart';

/// Kerangka aplikasi dengan menu bawah.
class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell>
    with SingleTickerProviderStateMixin {
  /// Tab yang baru dibuka muncul perlahan.
  late final _fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
    value: 1,
  );

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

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
    // Pengingat salat diperbarui setiap aplikasi dibuka, di tab mana pun.
    ref.listen(prayerReminderProvider, (_, _) {});
    // Unduhan murottal dicocokkan dengan server secara berkala.
    ref.listen(recitationDownloadsProvider, (_, _) {});
    ref.listen(mainTabProvider, (_, _) {
      if (!MediaQuery.disableAnimationsOf(context)) _fade.forward(from: 0.2);
    });

    return PopScope(
      // Tombol kembali Android menuju Beranda dulu, baru keluar.
      canPop: current == MainTab.home,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) tabs.open(MainTab.home);
      },
      child: Scaffold(
        body: FadeTransition(
          opacity: _fade,
          child: IndexedStack(
            index: current.index,
            children: [
              for (final tab in MainTab.values)
                _opened.contains(tab)
                    ? TickerMode(enabled: tab == current, child: _screen(tab))
                    : const SizedBox.shrink(),
            ],
          ),
        ),
        bottomNavigationBar: MainMenuBar(
          current: current,
          onSelected: tabs.open,
        ),
      ),
    );
  }
}
