
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../quran/data/models/last_read.dart';
import '../../../quran/presentation/providers/last_read_provider.dart';
import '../../../quran/presentation/screens/quran_reader_screen.dart';

class LastReadCard extends ConsumerWidget {
  const LastReadCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lastReadAsync = ref.watch(lastReadProvider);

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: lastReadAsync.when(
          loading: () => const SizedBox(
            height: 70,
            child: Center(
              child: CircularProgressIndicator(),
            ),
          ),
          error: (error, stackTrace) => _buildError(ref),
          data: (lastRead) {
            if (lastRead == null) {
              return _buildEmpty(context);
            }

            return _buildLastRead(context, lastRead);
          },
        ),
      ),
    );
  }

  // Belum ada riwayat bacaan
  Widget _buildEmpty(BuildContext context) {
    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => const QuranReaderScreen(initialPage: 1),
          ),
        );
      },
      borderRadius: BorderRadius.circular(16),
      child: Row(
        children: [
          _buildIcon(context),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Mulai Baca dari Awal',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Mulai perjalanan tilawahmu dari Surah Al-Fatihah.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.arrow_forward_ios_rounded,
            size: 16,
          ),
        ],
      ),
    );
  }

  // Sudah ada riwayat bacaan
  Widget _buildLastRead(
      BuildContext context,
      LastRead lastRead,
      ) {
    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => QuranReaderScreen(
              initialPage: lastRead.pageNumber,
            ),
          ),
        );
      },
      borderRadius: BorderRadius.circular(16),
      child: Row(
        children: [
          _buildIcon(context),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Terakhir Dibaca',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  lastRead.surahName,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Ayat ${lastRead.ayahNumber} • '
                      'Halaman ${lastRead.pageNumber}',
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.arrow_forward_ios_rounded,
            size: 16,
          ),
        ],
      ),
    );
  }

  Widget _buildError(WidgetRef ref) {
    return Row(
      children: [
        const Expanded(
          child: Text('Tidak dapat membaca progres bacaan.'),
        ),
        IconButton(
          onPressed: () {
            ref.invalidate(lastReadProvider);
          },
          icon: const Icon(Icons.refresh),
        ),
      ],
    );
  }

  Widget _buildIcon(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Icon(
        Icons.menu_book_rounded,
        color: primary,
        size: 26,
      ),
    );
  }
}
