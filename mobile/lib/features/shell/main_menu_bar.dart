import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../profile/account_photo.dart';
import '../quran/presentation/widgets/quran_audio_bar.dart';
import 'main_tab.dart';

/// Menu bawah beserta pemutar murottal di atasnya.
class MainMenuBar extends StatelessWidget {
  const MainMenuBar({
    super.key,
    required this.current,
    required this.onSelected,
  });

  final MainTab current;
  final ValueChanged<MainTab> onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Murottal tetap bisa dihentikan setelah mushaf ditutup.
        const QuranAudioBar(atScreenBottom: false),
        Material(
          color: palette.card,
          elevation: 8,
          shadowColor: palette.shadow,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 5,
                height: 54,
                child: _Highlight(index: current.index),
              ),
              NavigationBar(
                backgroundColor: Colors.transparent,
                elevation: 0,
                selectedIndex: current.index,
                onDestinationSelected: (index) =>
                    onSelected(MainTab.values[index]),
                destinations: [
                  for (final tab in MainTab.values)
                    NavigationDestination(
                      icon: _TabIcon(tab, tab.icon),
                      selectedIcon: _PoppingIcon(
                        _TabIcon(tab, tab.selectedIcon),
                      ),
                      label: tab.label,
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Latar menu terpilih, yang bergeser ke menu berikutnya.
class _Highlight extends StatelessWidget {
  const _Highlight({required this.index});

  final int index;

  @override
  Widget build(BuildContext context) {
    final last = MainTab.values.length - 1;

    return AnimatedAlign(
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      alignment: Alignment(index / last * 2 - 1, 0),
      child: FractionallySizedBox(
        widthFactor: 1 / MainTab.values.length,
        heightFactor: 1,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Theme.of(
                context,
              ).colorScheme.secondary.withValues(alpha: 0.38),
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ikon menu. Menu Profil memakai foto akun Google jika ada.
class _TabIcon extends StatelessWidget {
  const _TabIcon(this.tab, this.icon);

  final MainTab tab;
  final IconData icon;

  @override
  Widget build(BuildContext context) => tab == MainTab.profile
      ? AccountPhoto(size: 26, fallback: Icon(icon))
      : Icon(icon);
}

/// Ikon yang membesar sebentar saat menunya dipilih.
class _PoppingIcon extends StatelessWidget {
  const _PoppingIcon(this.icon);

  final Widget icon;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween(begin: 0.7, end: 1.0),
    duration: const Duration(milliseconds: 380),
    curve: Curves.easeOutBack,
    builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
    child: icon,
  );
}
