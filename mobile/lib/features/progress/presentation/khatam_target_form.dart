import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/widgets/duotone_icon.dart';
import '../data/khatam_progress.dart';
import 'quran_progress_provider.dart';
import 'widgets/progress_parts.dart';

/// Pilihan target membaca. [isFirst] saat Progress Mengaji pertama kali dibuka.
class KhatamTargetForm extends ConsumerStatefulWidget {
  const KhatamTargetForm({
    super.key,
    required this.isFirst,
    this.current,
    this.onSaved,
  });

  final bool isFirst;

  /// Target yang berlaku. Null jika tanpa target.
  final int? current;
  final VoidCallback? onSaved;

  @override
  ConsumerState<KhatamTargetForm> createState() => _KhatamTargetFormState();
}

class _KhatamTargetFormState extends ConsumerState<KhatamTargetForm> {
  static const _plans = [(1, 30), (2, 60), (3, 90), (6, 180)];

  late int? _daily = widget.isFirst
      ? KhatamProgress.dailyFor(90)
      : widget.current;

  Future<void> _choose() async {
    final amount = await askDailyAmount(
      context,
      unit: 'halaman',
      max: KhatamProgress.totalPages,
      initial: _daily,
    );
    if (amount != null && mounted) setState(() => _daily = amount);
  }

  Future<void> _save() async {
    await ref.read(quranProgressProvider.notifier).setKhatamTarget(_daily);
    widget.onSaved?.call();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final isCustom =
        _daily != null &&
        _plans.every((plan) => KhatamProgress.dailyFor(plan.$2) != _daily);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        if (widget.isFirst) ...[
          const DuotoneIcon(AppIcons.chartBar, size: 44),
          const SizedBox(height: 10),
          Text(
            'Berapa target mengaji Anda?',
            textAlign: TextAlign.center,
            style: text.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            'Halaman yang Anda baca di mushaf Salima tercatat sendiri. Target '
            'bisa diubah kapan saja.',
            textAlign: TextAlign.center,
            style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
        ],
        for (final (months, days) in _plans)
          TargetOption(
            title: 'Khatam dalam $months bulan',
            subtitle: '${KhatamProgress.dailyFor(days)} halaman sehari',
            isSelected: _daily == KhatamProgress.dailyFor(days),
            onTap: () => setState(() => _daily = KhatamProgress.dailyFor(days)),
          ),
        TargetOption(
          title: 'Tentukan sendiri',
          subtitle: isCustom
              ? '$_daily halaman sehari'
              : 'Pilih jumlah halaman sehari',
          isSelected: isCustom,
          onTap: _choose,
        ),
        TargetOption(
          title: 'Tanpa target',
          subtitle: 'Hanya mencatat bacaan',
          isSelected: _daily == null,
          onTap: () => setState(() => _daily = null),
        ),
        const SizedBox(height: 6),
        ElevatedButton(
          onPressed: _save,
          child: Text(widget.isFirst ? 'Mulai' : 'Simpan target'),
        ),
      ],
    );
  }
}
