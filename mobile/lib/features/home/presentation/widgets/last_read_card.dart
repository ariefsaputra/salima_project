import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/icon_tile.dart';
import '../../../quran/presentation/providers/last_read_provider.dart';
import '../../../quran/presentation/screens/quran_reader_screen.dart';

class LastReadCard extends ConsumerWidget {
  const LastReadCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ref
          .watch(lastReadProvider)
          .when(
            loading: () => const SizedBox(
              height: 80,
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (_, _) => ListTile(
              title: const Text('Tidak dapat membaca progres bacaan.'),
              trailing: IconButton(
                tooltip: 'Coba lagi',
                onPressed: () => ref.invalidate(lastReadProvider),
                icon: const Icon(Icons.refresh),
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
          ),
    );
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

    return InkWell(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => QuranReaderScreen(initialPage: page)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            const IconTile(
              Icons.menu_book_rounded,
              color: AppColors.softGold,
              background: AppColors.forestGreen,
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
              radius: 18,
              backgroundColor: AppColors.forestGreen,
              child: Icon(
                Icons.arrow_forward_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
