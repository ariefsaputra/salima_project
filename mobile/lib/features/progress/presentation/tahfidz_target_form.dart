import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../quran/data/models/surah.dart';
import '../data/progress_targets.dart';
import 'quran_progress_provider.dart';
import 'widgets/progress_parts.dart';

class TahfidzTargetForm extends ConsumerStatefulWidget {
  const TahfidzTargetForm({
    super.key,
    required this.surahs,
    this.current,
    this.onSaved,
  });

  final List<Surah> surahs;
  final TahfidzTarget? current;
  final VoidCallback? onSaved;

  @override
  ConsumerState<TahfidzTargetForm> createState() => _TahfidzTargetFormState();
}

class _TahfidzTargetFormState extends ConsumerState<TahfidzTargetForm> {
  static const _amounts = [1, 3, 5, 10];
  static const _maxDaily = 286;

  late TahfidzScope _scope = widget.current?.scope ?? TahfidzScope.juz;
  late int? _number = widget.current == null ? 30 : widget.current!.number;
  late bool _fromLast = widget.current?.fromLast ?? true;
  late int _daily = widget.current?.dailyVerses ?? 5;

  void _select(TahfidzScope scope, int? number) => setState(() {
    _scope = scope;
    _number = number;
  });

  Future<void> _pick(
    TahfidzScope scope,
    String title,
    List<String> labels,
  ) async {
    final number = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        builder: (context, controller) => ListView.builder(
          controller: controller,
          itemCount: labels.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return ListTile(
                title: Text(
                  title,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              );
            }
            final isSelected = _scope == scope && _number == index;
            return ListTile(
              title: Text(labels[index - 1]),
              selected: isSelected,
              trailing: isSelected
                  ? const Icon(
                      AppIcons.checkCircle,
                      color: AppColors.forestGreen,
                    )
                  : null,
              onTap: () => Navigator.pop(context, index),
            );
          },
        ),
      ),
    );
    if (number != null && mounted) _select(scope, number);
  }

  Future<void> _chooseAmount() async {
    final amount = await askDailyAmount(
      context,
      unit: 'ayat',
      max: _maxDaily,
      initial: _daily,
    );
    if (amount != null && mounted) setState(() => _daily = amount);
  }

  Future<void> _save() async {
    await ref
        .read(quranProgressProvider.notifier)
        .setTahfidzTarget(
          scope: _scope,
          number: _number,
          fromLast: _scope != TahfidzScope.surah && _fromLast,
          dailyVerses: _daily,
        );
    widget.onSaved?.call();
  }

  @override
  Widget build(BuildContext context) {
    final isLastJuz = _scope == TahfidzScope.juz && _number == 30;
    final isOtherJuz = _scope == TahfidzScope.juz && !isLastJuz;
    final surah = _scope != TahfidzScope.surah
        ? null
        : widget.surahs.where((surah) => surah.number == _number).firstOrNull;
    final isCustom = !_amounts.contains(_daily);

    Widget heading(String label) => Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 10),
      child: Text(
        label,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 15),
      ),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        heading('Apa yang ingin dihafal?'),
        TargetOption(
          title: 'Juz 30',
          subtitle: '37 surah, 564 ayat',
          isSelected: isLastJuz,
          onTap: () => _select(TahfidzScope.juz, 30),
        ),
        TargetOption(
          title: isOtherJuz ? 'Juz $_number' : 'Juz lain',
          subtitle: isOtherJuz ? 'Ketuk untuk mengganti' : 'Pilih dari 30 juz',
          isSelected: isOtherJuz,
          onTap: () => _pick(TahfidzScope.juz, 'Pilih juz', [
            for (var juz = 1; juz <= 30; juz++) 'Juz $juz',
          ]),
        ),
        TargetOption(
          title: surah == null ? 'Surah tertentu' : 'Surah ${surah.nameLatin}',
          subtitle: surah == null
              ? 'Misalnya Al-Mulk atau Al-Kahf'
              : '${surah.numberOfAyahs} ayat',
          isSelected: surah != null,
          onTap: () => _pick(TahfidzScope.surah, 'Pilih surah', [
            for (final surah in widget.surahs)
              '${surah.number}. ${surah.nameLatin}',
          ]),
        ),
        TargetOption(
          title: "Seluruh Al-Qur'an",
          subtitle: '30 juz, 6.236 ayat',
          isSelected: _scope == TahfidzScope.quran,
          onTap: () => _select(TahfidzScope.quran, null),
        ),
        if (_scope != TahfidzScope.surah) ...[
          heading('Urutan hafalan'),
          Wrap(
            spacing: 8,
            children: [
              _Choice(
                label: 'Dari surah terakhir',
                isSelected: _fromLast,
                onTap: () => setState(() => _fromLast = true),
              ),
              _Choice(
                label: 'Dari surah awal',
                isSelected: !_fromLast,
                onTap: () => setState(() => _fromLast = false),
              ),
            ],
          ),
        ],
        heading('Hafalan baru sehari'),
        Wrap(
          spacing: 8,
          children: [
            for (final amount in _amounts)
              _Choice(
                label: '$amount ayat',
                isSelected: _daily == amount,
                onTap: () => setState(() => _daily = amount),
              ),
            _Choice(
              label: isCustom ? '$_daily ayat' : 'Lainnya',
              isSelected: isCustom,
              onTap: _chooseAmount,
            ),
          ],
        ),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: _save,
          child: Text(widget.current == null ? 'Mulai' : 'Simpan target'),
        ),
      ],
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ChoiceChip(
    label: Text(label),
    selected: isSelected,
    showCheckmark: false,
    onSelected: (_) => onTap(),
    shape: const StadiumBorder(),
    backgroundColor: AppColors.surface,
    selectedColor: const Color(0xFFE1EAE0),
    side: BorderSide(color: isSelected ? AppColors.sage : AppColors.border),
    labelStyle: TextStyle(
      fontSize: 13,
      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
      color: isSelected ? AppColors.forestGreen : AppColors.textPrimary,
    ),
  );
}
