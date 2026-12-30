import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/widgets/loaded_fade.dart';
import '../../../../core/widgets/pressable_card.dart';
import '../../../quran/presentation/providers/last_read_provider.dart';
import '../../../quran/presentation/screens/quran_reader_screen.dart';
import '../../../tafsir/presentation/widgets/book_art.dart';

class LastReadCard extends ConsumerWidget {
  const LastReadCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final content = ref
        .watch(lastReadProvider)
        .when(
          loading: () => const Card(
            child: SizedBox(
              height: 100,
              child: Center(child: CircularProgressIndicator()),
            ),
          ),
          error: (_, _) => Card(
            child: ListTile(
              title: const Text('Tidak dapat membaca progres bacaan.'),
              trailing: IconButton(
                tooltip: 'Coba lagi',
                onPressed: () => ref.invalidate(lastReadProvider),
                icon: const Icon(AppIcons.arrowClockwise),
              ),
            ),
          ),
          data: (lastRead) => lastRead == null
              ? const _Content(
                  title: 'Mulai Baca dari Awal',
                  detail: 'Mulai tilawahmu dari Surah Al-Fatihah.',
                  page: 1,
                )
              : _Content(
                  caption: 'Terakhir Dibaca',
                  title: lastRead.surahName,
                  detail:
                      'Ayat ${lastRead.ayahNumber} • '
                      'Halaman ${lastRead.pageNumber}',
                  page: lastRead.pageNumber,
                ),
        );

    return LoadedFade(child: content);
  }
}

class _Content extends StatelessWidget {
  const _Content({
    this.caption,
    required this.title,
    required this.detail,
    required this.page,
  });

  final String? caption;
  final String title;
  final String detail;
  final int page;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return PressableCard(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => QuranReaderScreen(initialPage: page)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              width: 84,
              height: 76,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.md),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFFF3EAD3), Color(0xFFD9CBA8)],
                ),
              ),
              child: const Center(child: OrnateBook()),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (caption case final caption?)
                    Text(caption, style: text.bodySmall),
                  Text(title, style: text.titleMedium),
                  const SizedBox(height: 2),
                  Text(detail, style: text.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const CircleAvatar(
              radius: 20,
              backgroundColor: AppColors.forestGreen,
              child: Icon(AppIcons.arrowRight, color: Colors.white, size: 20),
            ),
          ],
        ),
      ),
    );
  }
}
