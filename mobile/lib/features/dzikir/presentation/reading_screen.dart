import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/number_badge.dart';
import '../../quran/presentation/providers/quran_provider.dart';
import '../../quran/presentation/widgets/mushaf_page_view.dart';
import '../data/dzikir.dart';

class ReadingScreen extends StatelessWidget {
  const ReadingScreen(this.collection, {super.key});

  final DzikirCollection collection;

  @override
  Widget build(BuildContext context) {
    final readings = collection.readings;

    return Scaffold(
      appBar: AppBar(title: Text(collection.title)),
      // Column, bukan ListView.builder: hitungan tiap kartu harus tetap ada
      // saat kartunya tergulir keluar layar.
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        child: Column(
          children: [
            for (final (index, reading) in readings.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _ReadingCard(number: index + 1, reading: reading),
              ),
          ],
        ),
      ),
    );
  }
}

class _ReadingCard extends StatelessWidget {
  const _ReadingCard({required this.number, required this.reading});

  final int number;
  final DzikirReading reading;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                NumberBadge(number, color: AppColors.softGold),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    reading.title,
                    style: text.titleMedium?.copyWith(fontSize: 15),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (reading.practice case final practice?) ...[
              Text(
                practice,
                style: text.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
            ],
            if (reading.arabic case final arabic?) _Arabic(arabic),
            if (reading.latin case final latin?) ...[
              const SizedBox(height: 12),
              Text(
                latin,
                style: text.bodyMedium?.copyWith(
                  fontStyle: FontStyle.italic,
                  color: AppColors.success,
                ),
              ),
            ],
            if (reading.translation case final translation?) ...[
              const SizedBox(height: 12),
              Text(translation, style: text.bodyMedium),
            ],
            if (reading.verses.isNotEmpty) _Verses(reading.verses),
            for (final (label, target) in reading.counters)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: _Counter(label, target),
              ),
            const SizedBox(height: 8),
            const Divider(height: 1),
            if (reading.hadith case final hadith?)
              _HadithSource(hadith)
            else
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'Al-Qur\'an ${reading.verses.join(', ')}',
                  style: text.bodySmall,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Arabic extends StatelessWidget {
  const _Arabic(
    this.text, {
    this.font = AppTypography.arabicFont,
    this.size = 24,
  });

  final String text;
  final String font;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      textDirection: TextDirection.rtl,
      style: TextStyle(
        fontFamily: font,
        fontSize: size,
        height: 2,
        color: AppColors.textPrimary,
      ),
    );
  }
}

/// Ayat dari data Al-Qur'an aplikasi, dengan font dan terjemahan yang sama
/// seperti di detail surah.
class _Verses extends ConsumerWidget {
  const _Verses(this.ranges);

  final List<VerseRange> ranges;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final ayahs = [
      for (final range in ranges)
        for (final key in range.keys) ref.watch(ayahProvider(key)),
    ];

    if (ayahs.any((ayah) => ayah.hasError)) {
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => ref.invalidate(surahChunkProvider),
          icon: const Icon(AppIcons.arrowClockwise),
          label: const Text('Ayat gagal dimuat. Coba lagi'),
        ),
      );
    }
    if (ayahs.any((ayah) => !ayah.hasValue)) {
      return const SizedBox(
        height: 80,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (ayahs.any((ayah) => ayah.value == null)) {
      return Text('Ayat ini belum tersedia di server.', style: text.bodySmall);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final range in ranges) ...[
          _Arabic(
            ayahs
                .map((ayah) => ayah.value!)
                .where((ayah) => ayah.surahNumber == range.surah)
                .map((ayah) => ayah.text)
                .join(' '),
            font: MushafFont.uthmani,
            size: 26,
          ),
          const SizedBox(height: 12),
          for (final ayah in ayahs)
            if (ayah.value!.surahNumber == range.surah)
              Text(ayah.value!.translation, style: text.bodyMedium),
        ],
      ],
    );
  }
}

/// Penghitung untuk bacaan yang diulang.
class _Counter extends StatefulWidget {
  const _Counter(this.label, this.target);

  final String label;
  final int target;

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int _count = 0;

  @override
  Widget build(BuildContext context) {
    final done = _count >= widget.target;

    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            onPressed: done
                ? null
                : () {
                    HapticFeedback.lightImpact();
                    setState(() => _count++);
                  },
            icon: Icon(done ? AppIcons.checkCircle : AppIcons.handTap),
            label: Text(
              done
                  ? '${widget.label} ${widget.target} kali selesai'
                  : '${widget.label} $_count dari ${widget.target}',
            ),
          ),
        ),
        if (_count > 0)
          IconButton(
            tooltip: 'Ulangi hitungan',
            icon: const Icon(AppIcons.arrowCounterClockwise),
            onPressed: () => setState(() => _count = 0),
          ),
      ],
    );
  }
}

/// Perawi dan derajat hadis. Dibuka untuk membaca hadis utuhnya.
class _HadithSource extends StatelessWidget {
  const _HadithSource(this.hadith);

  final Hadith hadith;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 12),
        trailing: const Icon(AppIcons.caretDown, size: 20),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        title: Text(hadith.attribution, style: text.labelLarge),
        subtitle: Text(
          '${hadith.grade} · Baca hadis lengkap',
          style: text.bodySmall?.copyWith(color: AppColors.success),
        ),
        children: [
          _Arabic(hadith.arabic, size: 20),
          const SizedBox(height: 12),
          Text(hadith.translation, style: text.bodyMedium),
          const SizedBox(height: 12),
          SelectableText('Sumber: ${hadith.url}', style: text.bodySmall),
        ],
      ),
    );
  }
}
