import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum MainTab {
  home('Beranda', Icons.home_outlined, Icons.home_rounded),
  quran('Al-Qur\'an', Icons.menu_book_outlined, Icons.menu_book_rounded),
  prayer('Jadwal', Icons.mosque_outlined, Icons.mosque_rounded),
  bookmarks('Bookmark', Icons.bookmark_border_rounded, Icons.bookmark_rounded),
  about('Tentang', Icons.info_outline_rounded, Icons.info_rounded);

  const MainTab(this.label, this.icon, this.selectedIcon);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

final mainTabProvider = NotifierProvider<MainTabNotifier, MainTab>(
  MainTabNotifier.new,
);

class MainTabNotifier extends Notifier<MainTab> {
  @override
  MainTab build() => MainTab.home;

  void open(MainTab tab) => state = tab;
}
