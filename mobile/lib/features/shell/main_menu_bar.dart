import 'package:flutter/material.dart';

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
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Murottal tetap bisa dihentikan setelah mushaf ditutup.
        const QuranAudioBar(atScreenBottom: false),
        NavigationBar(
          selectedIndex: current.index,
          onDestinationSelected: (index) => onSelected(MainTab.values[index]),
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
    );
  }
}
