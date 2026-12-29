import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_icons.dart';
import '../../../core/widgets/menu_card.dart';
import '../../../core/widgets/segmented_pill.dart';
import 'dzikir_provider.dart';
import 'reading_screen.dart';
import 'tasbih_screen.dart';

class DzikirScreen extends ConsumerStatefulWidget {
  const DzikirScreen({super.key});

  @override
  ConsumerState<DzikirScreen> createState() => _DzikirScreenState();
}

class _DzikirScreenState extends ConsumerState<DzikirScreen> {
  static const _icons = {
    'pagi': AppIcons.sunHorizon,
    'petang': AppIcons.moonStars,
    'setelah-salat': AppIcons.mosque,
    'tidur': AppIcons.bed,
    'quran': AppIcons.bookOpen,
  };

  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final collections = ref.watch(dzikirCollectionsProvider);
    final showsDoa = _tab == 1;

    void push(Widget screen) =>
        Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

    return Scaffold(
      appBar: AppBar(title: const Text('Dzikir & Doa')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          SegmentedPill(
            labels: const ['Dzikir', 'Doa'],
            selected: _tab,
            onSelected: (tab) => setState(() => _tab = tab),
          ),
          const SizedBox(height: 16),
          ...collections.when(
            loading: () => const [Center(child: CircularProgressIndicator())],
            error: (_, _) => const [Text('Bacaan tidak dapat dibuka.')],
            data: (items) => [
              for (final item in items)
                if (item.isDoa == showsDoa)
                  MenuCard(
                    icon: _icons[item.id] ?? AppIcons.handsPraying,
                    title: item.title,
                    subtitle: item.subtitle,
                    onTap: () => push(ReadingScreen(item)),
                  ),
            ],
          ),
          if (!showsDoa)
            MenuCard(
              icon: AppIcons.handTap,
              title: 'Tasbih Digital',
              subtitle: 'Hitung dzikir dengan mudah',
              onTap: () => push(const TasbihScreen()),
            ),
        ],
      ),
    );
  }
}
