import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_icons.dart';

enum MainTab {
  home('Beranda', AppIcons.house, AppIcons.houseFill),
  quran('Al-Qur\'an', AppIcons.bookOpen, AppIcons.bookOpenFill),
  worship('Ibadah', AppIcons.mosque, AppIcons.mosqueFill),
  knowledge('Ilmu', AppIcons.graduationCap, AppIcons.graduationCapFill),
  profile('Profil', AppIcons.userCircle, AppIcons.userCircleFill);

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
