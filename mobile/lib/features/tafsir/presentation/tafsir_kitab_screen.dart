import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_radius.dart';
import '../../about/about_screen.dart';
import '../../quran/data/models/tafsir.dart';
import '../../quran/presentation/providers/last_read_provider.dart';
import '../../quran/presentation/providers/quran_provider.dart';
import '../../quran/presentation/widgets/quran_message.dart';
import '../../shell/main_menu_bar.dart';
import '../../shell/main_tab.dart';
import 'tafsir_provider.dart';
import 'tafsir_verse_screen.dart';
import 'widgets/book_art.dart';

/// Pilihan kitab, lalu lanjut ke ayat yang terakhir dibaca.
class TafsirKitabScreen extends ConsumerWidget {
  const TafsirKitabScreen({super.key});

  Future<void> _continue(BuildContext context, WidgetRef ref) async {
    try {
      final surahs = await ref.read(surahListProvider.future);
      final lastRead = await ref.read(lastReadProvider.future);
      if (!context.mounted) return;

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => TafsirVerseScreen(
            surah: surahs.firstWhere(
              (surah) => surah.number == (lastRead?.surahNumber ?? 1),
            ),
            ayahNumber: lastRead?.ayahNumber ?? 1,
          ),
        ),
      );
    } on ApiException catch (error) {
      ref.invalidate(surahListProvider);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kitabs = ref.watch(tafsirKitabsProvider);
    final selected = ref.watch(tafsirKitabProvider).value;

    return Scaffold(
      bottomNavigationBar: MainMenuBar(
        current: MainTab.quran,
        onSelected: (tab) {
          ref.read(mainTabProvider.notifier).open(tab);
          Navigator.of(context).popUntil((route) => route.isFirst);
        },
      ),
      body: Column(
        children: [
          Expanded(
            child: CustomScrollView(
              slivers: [
                const SliverToBoxAdapter(child: _Header()),
                ...kitabs.when(
                  loading: () => const [
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  ],
                  error: (error, _) => [
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: QuranMessage(
                        icon: AppIcons.cloudSlash,
                        title: 'Daftar kitab belum dapat dimuat',
                        message: error is ApiException
                            ? error.message
                            : 'Terjadi kesalahan saat menyiapkan kitab.',
                        onRetry: () => ref.invalidate(tafsirKitabsProvider),
                      ),
                    ),
                  ],
                  data: (items) => [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                      sliver: SliverToBoxAdapter(
                        child: Text(
                          'Pilih Kitab Tafsir',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      sliver: SliverList.builder(
                        itemCount: items.length,
                        itemBuilder: (_, index) => _KitabCard(
                          kitab: items[index],
                          variant: index,
                          isSelected: items[index].id == selected?.id,
                          onTap: () => ref
                              .read(chosenKitabProvider.notifier)
                              .choose(items[index].id),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (selected != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: ElevatedButton(
                onPressed: () => _continue(context, ref),
                child: const Row(
                  children: [
                    SizedBox(width: 24),
                    Expanded(
                      child: Text('Lanjutkan', textAlign: TextAlign.center),
                    ),
                    Icon(AppIcons.arrowRight),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return ClipPath(
      clipper: const _WaveClipper(),
      child: ColoredBox(
        color: AppColors.softGold,
        child: ClipPath(
          clipper: const _WaveClipper(lift: 10),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF0F3D32), Color(0xFF2B6B57)],
              ),
            ),
            child: Stack(
              children: [
                const Positioned(
                  right: -18,
                  bottom: 22,
                  width: 196,
                  child: OrnateBook(),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppBar(
                      backgroundColor: Colors.transparent,
                      foregroundColor: Colors.white,
                      title: const Text(
                        'Tafsir',
                        style: TextStyle(color: Colors.white),
                      ),
                      actions: [
                        IconButton(
                          tooltip: 'Sumber tafsir',
                          color: Colors.white,
                          icon: const Icon(AppIcons.info),
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const AboutScreen(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 170, 64),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tafsir\nAl-Qur\'an',
                            style: text.headlineLarge?.copyWith(
                              color: Colors.white,
                              height: 1.15,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Memahami makna ayat berdasarkan penjelasan '
                            'para ulama.',
                            style: text.bodyMedium?.copyWith(
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WaveClipper extends CustomClipper<Path> {
  const _WaveClipper({this.lift = 0});

  /// Jarak gelombang dari tepi bawah, untuk garis emas di bawahnya.
  final double lift;

  @override
  Path getClip(Size size) {
    final (w, h) = (size.width, size.height - lift);
    return Path()
      ..lineTo(0, h - 18)
      ..cubicTo(w * 0.28, h - 52, w * 0.52, h + 12, w * 0.78, h - 6)
      ..quadraticBezierTo(w * 0.92, h - 16, w, h - 34)
      ..lineTo(w, 0)
      ..close();
  }

  @override
  bool shouldReclip(_WaveClipper old) => old.lift != lift;
}

class _KitabCard extends StatelessWidget {
  const _KitabCard({
    required this.kitab,
    required this.variant,
    required this.isSelected,
    required this.onTap,
  });

  final TafsirKitab kitab;
  final int variant;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final palette = AppPalette.of(context);

    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: isSelected,
      child: Card(
        clipBehavior: Clip.antiAlias,
        margin: const EdgeInsets.only(bottom: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(
            color: isSelected ? colors.primary : palette.border,
            width: isSelected ? 1.5 : 0.5,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                BookStack(variant: variant),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(kitab.name, style: text.titleMedium),
                      const SizedBox(height: 2),
                      Text(kitab.author, style: text.bodySmall),
                      const SizedBox(height: 4),
                      Text(
                        kitab.languageLabel,
                        style: text.bodySmall?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  isSelected ? AppIcons.checkCircleFill : AppIcons.circle,
                  color: isSelected ? colors.primary : palette.textSecondary,
                  size: 26,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
