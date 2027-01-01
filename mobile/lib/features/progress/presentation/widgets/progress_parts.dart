import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_typography.dart';

/// Kartu hijau di atas layar: lingkaran persentase dan ringkasannya.
class ProgressHero extends StatelessWidget {
  const ProgressHero({
    super.key,
    required this.fraction,
    required this.percent,
    required this.percentLabel,
    required this.caption,
    required this.count,
    required this.countLabel,
    required this.details,
    this.action,
  });

  final double fraction;
  final int percent;
  final String percentLabel;
  final String caption;
  final int count;
  final String countLabel;
  final List<String> details;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    const soft = TextStyle(
      fontSize: 12,
      height: 1.35,
      color: Color(0xFFE3EEE8),
    );

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2B7A62), AppColors.forestGreen],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _Ring(fraction: fraction, percent: percent, label: percentLabel),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Text(caption, style: soft),
                    CountText(
                      count: count,
                      label: countLabel,
                      color: Colors.white,
                      labelColor: Colors.white,
                    ),
                    for (final detail in details) Text(detail, style: soft),
                  ],
                ),
              ),
            ],
          ),
          if (action case final action?) ...[
            const SizedBox(height: 16),
            action,
          ],
        ],
      ),
    );
  }
}

class _Ring extends StatelessWidget {
  const _Ring({
    required this.fraction,
    required this.percent,
    required this.label,
  });

  final double fraction;
  final int percent;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$percent persen $label',
    excludeSemantics: true,
    child: SizedBox.square(
      dimension: 104,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.square(
            dimension: 95,
            child: CircularProgressIndicator(
              value: fraction,
              strokeWidth: 9,
              strokeCap: StrokeCap.round,
              color: AppColors.softGold,
              backgroundColor: const Color(0x2EFFFFFF),
            ),
          ),
          // Lingkarannya tidak ikut membesar bersama huruf.
          MediaQuery.withNoTextScaling(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$percent%',
                  style: const TextStyle(
                    fontFamily: AppTypography.headingFont,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                    color: Colors.white,
                  ),
                ),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFFE3EEE8),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// Angka besar dengan keterangan, misalnya "186 dari 604 halaman".
class CountText extends StatelessWidget {
  const CountText({
    super.key,
    required this.count,
    required this.label,
    this.color = AppColors.textPrimary,
    this.labelColor = AppColors.textSecondary,
  });

  final int count;
  final String label;
  final Color color;
  final Color labelColor;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      text: '$count',
      style: TextStyle(
        fontFamily: AppTypography.headingFont,
        fontSize: 24,
        fontWeight: FontWeight.w700,
        height: 1.2,
        color: color,
      ),
      children: [
        TextSpan(
          text: ' $label',
          style: TextStyle(
            fontFamily: AppTypography.bodyFont,
            fontSize: 14,
            fontWeight: FontWeight.w400,
            color: labelColor,
          ),
        ),
      ],
    ),
  );
}

/// Kartu putih berjudul.
class ProgressSection extends StatelessWidget {
  const ProgressSection({
    super.key,
    required this.title,
    this.note,
    this.action,
    required this.child,
  });

  final String title;
  final String? note;

  /// Tombol di kanan judul, menggantikan [note].
  final Widget? action;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(title, style: text.titleMedium)),
                if (note case final note?)
                  Expanded(
                    child: Text(
                      note,
                      textAlign: TextAlign.end,
                      style: text.bodySmall,
                    ),
                  ),
                if (action case final action?)
                  TextButtonTheme(
                    data: TextButtonThemeData(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                    child: action,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}

/// Target hari ini dengan batang kemajuannya.
class DailyTargetBar extends StatelessWidget {
  const DailyTargetBar({
    super.key,
    required this.done,
    required this.daily,
    required this.unit,
  });

  final int done;
  final int daily;

  /// "halaman" atau "ayat".
  final String unit;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10,
    children: [
      CountText(count: done, label: 'dari $daily $unit'),
      LinearProgressIndicator(
        value: (done / daily).clamp(0, 1),
        minHeight: 8,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        color: AppColors.forestGreen,
        backgroundColor: const Color(0xFFE1EAE0),
      ),
      Text(
        done >= daily
            ? 'Alhamdulillah, target hari ini tercapai.'
            : '${daily - done} $unit lagi untuk target hari ini.',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ],
  );
}

/// Satu pilihan pada layar target.
class TargetOption extends StatelessWidget {
  const TargetOption({
    super.key,
    required this.title,
    required this.subtitle,
    required this.isSelected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(
        color: isSelected ? AppColors.forestGreen : AppColors.border,
        width: isSelected ? 1.5 : 1,
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        selected: isSelected,
        child: Material(
          color: isSelected ? const Color(0xFFEBF0E8) : AppColors.surface,
          shape: shape,
          child: InkWell(
            customBorder: shape,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        Text(
                          title,
                          style: text.titleMedium?.copyWith(fontSize: 15),
                        ),
                        Text(subtitle, style: text.bodySmall),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Icon(
                    isSelected ? AppIcons.checkCircleFill : AppIcons.circle,
                    color: isSelected
                        ? AppColors.forestGreen
                        : AppColors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Mengetik jumlah per hari. Mengembalikan null jika dibatalkan.
Future<int?> askDailyAmount(
  BuildContext context, {
  required String unit,
  required int max,
  int? initial,
}) => showDialog<int>(
  context: context,
  builder: (_) => _AmountDialog(unit: unit, max: max, initial: initial),
);

class _AmountDialog extends StatefulWidget {
  const _AmountDialog({required this.unit, required this.max, this.initial});

  final String unit;
  final int max;
  final int? initial;

  @override
  State<_AmountDialog> createState() => _AmountDialogState();
}

class _AmountDialogState extends State<_AmountDialog> {
  late final _controller = TextEditingController(
    text: widget.initial?.toString(),
  );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final amount = int.tryParse(_controller.text.trim());
    if (amount == null || amount < 1 || amount > widget.max) {
      setState(() => _error = 'Isi angka 1 sampai ${widget.max}.');
      return;
    }
    Navigator.pop(context, amount);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Berapa ${widget.unit} sehari?'),
    content: TextField(
      controller: _controller,
      autofocus: true,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(suffixText: widget.unit, errorText: _error),
      onSubmitted: (_) => _submit(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      TextButton(onPressed: _submit, child: const Text('Pilih')),
    ],
  );
}
