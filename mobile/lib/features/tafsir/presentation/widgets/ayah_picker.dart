import 'package:flutter/material.dart';

import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../quran/data/models/surah.dart';
import '../../../quran/presentation/widgets/surah_list_item.dart';

/// Memilih surah, lalu ayatnya. Null jika ditutup tanpa memilih.
///
/// Dengan [initial], pilihan ayat surah itu langsung tampil.
Future<(Surah, int)?> showAyahPicker(
  BuildContext context, {
  required List<Surah> surahs,
  Surah? initial,
  int? selectedAyah,
}) => showModalBottomSheet<(Surah, int)>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => FractionallySizedBox(
    heightFactor: 0.85,
    child: _AyahPicker(surahs, initial, selectedAyah),
  ),
);

class _AyahPicker extends StatefulWidget {
  const _AyahPicker(this.surahs, this.initial, this.selectedAyah);

  final List<Surah> surahs;
  final Surah? initial;
  final int? selectedAyah;

  @override
  State<_AyahPicker> createState() => _AyahPickerState();
}

class _AyahPickerState extends State<_AyahPicker> {
  late Surah? _surah = widget.initial;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final surah = _surah;
    return surah == null ? _buildSurahs() : _buildAyahs(surah);
  }

  Widget _buildSurahs() {
    final found = widget.surahs.where((s) => s.matches(_query)).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: TextField(
            decoration: const InputDecoration(
              hintText: 'Cari surah',
              prefixIcon: Icon(AppIcons.magnifyingGlass),
            ),
            onChanged: (text) => setState(() => _query = text),
          ),
        ),
        Expanded(
          child: found.isEmpty
              ? const Center(child: Text('Surah tidak ditemukan.'))
              : ListView.builder(
                  itemCount: found.length,
                  itemBuilder: (_, index) => SurahListItem(
                    surah: found[index],
                    onTap: () {
                      FocusScope.of(context).unfocus();
                      setState(() => _surah = found[index]);
                    },
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildAyahs(Surah surah) {
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final selected = surah.number == widget.initial?.number
        ? widget.selectedAyah
        : null;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${surah.nameLatin} · pilih ayat',
                  style: text.titleMedium,
                ),
              ),
              TextButton(
                onPressed: () => setState(() {
                  _surah = null;
                  _query = '';
                }),
                child: const Text('Ganti surah'),
              ),
            ],
          ),
        ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 64,
              mainAxisExtent: 48,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
            ),
            itemCount: surah.numberOfAyahs,
            itemBuilder: (_, index) {
              final ayah = index + 1;
              final isSelected = ayah == selected;

              return OutlinedButton(
                style: OutlinedButton.styleFrom(
                  padding: EdgeInsets.zero,
                  side: BorderSide(color: AppPalette.of(context).border),
                  backgroundColor: isSelected ? colors.primary : null,
                  foregroundColor: isSelected ? colors.onPrimary : null,
                ),
                onPressed: () => Navigator.pop(context, (surah, ayah)),
                child: Text('$ayah', textScaler: TextScaler.noScaling),
              );
            },
          ),
        ),
      ],
    );
  }
}
