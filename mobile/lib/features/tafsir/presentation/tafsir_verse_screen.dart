import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_palette.dart';
import '../../quran/data/models/surah.dart';
import '../../quran/data/models/tafsir.dart';
import '../../quran/presentation/providers/quran_audio_provider.dart';
import '../../quran/presentation/providers/quran_provider.dart';
import '../../quran/presentation/widgets/bookmark_button.dart';
import '../../quran/presentation/widgets/mushaf_page_view.dart';
import '../../quran/presentation/widgets/quran_audio_bar.dart';
import '../../quran/presentation/widgets/translation_credit.dart';
import '../../quran/presentation/widgets/translation_remark.dart';
import 'tafsir_provider.dart';
import 'tafsir_reading_screen.dart';
import 'widgets/ayah_picker.dart';
import 'widgets/tafsir_text.dart';

/// Satu ayat dengan terjemahan dan awal tafsirnya.
class TafsirVerseScreen extends ConsumerStatefulWidget {
  const TafsirVerseScreen({
    super.key,
    required this.surah,
    required this.ayahNumber,
  });

  final Surah surah;
  final int ayahNumber;

  @override
  ConsumerState<TafsirVerseScreen> createState() => _TafsirVerseScreenState();
}

class _TafsirVerseScreenState extends ConsumerState<TafsirVerseScreen> {
  late Surah _surah = widget.surah;
  late int _ayah = widget.ayahNumber;
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _show(Surah surah, int ayah) {
    setState(() {
      _surah = surah;
      _ayah = ayah;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _pick({required bool fromSurahs}) async {
    final choice = await showAyahPicker(
      context,
      surahs: ref.read(surahListProvider).value ?? [_surah],
      initial: fromSurahs ? null : _surah,
      selectedAyah: _ayah,
    );
    if (choice != null && mounted) _show(choice.$1, choice.$2);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    // Dipantau supaya daftarnya siap saat pemilih surah dibuka.
    ref.watch(surahListProvider);
    final ayah = ref.watch(ayahProvider((_surah.number, _ayah)));

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_surah.nameLatin),
            Text(
              'Surah ke-${_surah.number} · ${_surah.numberOfAyahs} Ayat',
              style: text.bodySmall,
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Cari surah dan ayat',
            icon: const Icon(AppIcons.magnifyingGlass),
            onPressed: () => _pick(fromSurahs: true),
          ),
          BookmarkButton(
            surahNumber: _surah.number,
            ayahNumber: _ayah,
            pageNumber: ayah.value?.pageNumber,
          ),
          const SizedBox(width: 4),
        ],
      ),
      bottomNavigationBar: ref.watch(quranAudioProvider) == null
          ? _PlayBar(surah: _surah, ayah: _ayah)
          : const QuranAudioBar(),
      body: ListView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          _AyahPager(
            ayah: _ayah,
            count: _surah.numberOfAyahs,
            onChanged: (ayah) => _show(_surah, ayah),
            onPick: () => _pick(fromSurahs: false),
          ),
          const SizedBox(height: 16),
          ...ayah.when(
            loading: () => const [
              SizedBox(
                height: 160,
                child: Center(child: CircularProgressIndicator()),
              ),
            ],
            error: (_, _) => [
              _Notice(
                'Ayat gagal dimuat.',
                onRetry: () => ref.invalidate(
                  surahChunkProvider((_surah.number, ayahChunk(_ayah))),
                ),
              ),
            ],
            data: (value) => value == null
                ? const [_Notice('Teks ayat ini belum tersedia.')]
                : [
                    Text(
                      value.text,
                      textDirection: TextDirection.rtl,
                      style: TextStyle(
                        fontFamily: MushafFont.uthmani,
                        fontSize: 26,
                        height: 2,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    if (value.translation.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(value.translation, style: text.bodyMedium),
                      const SizedBox(height: 6),
                      if (value.remark == null)
                        const TranslationCredit()
                      else
                        TranslationRemark(value.remark),
                    ],
                  ],
          ),
          const SizedBox(height: 20),
          const _KitabChips(),
          const SizedBox(height: 14),
          _TafsirCard(surah: _surah, ayah: _ayah),
        ],
      ),
    );
  }
}

class _AyahPager extends StatelessWidget {
  const _AyahPager({
    required this.ayah,
    required this.count,
    required this.onChanged,
    required this.onPick,
  });

  final int ayah;
  final int count;
  final ValueChanged<int> onChanged;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          IconButton(
            tooltip: 'Ayat sebelumnya',
            color: colors.primary,
            icon: const Icon(AppIcons.caretLeft, size: 20),
            onPressed: ayah > 1 ? () => onChanged(ayah - 1) : null,
          ),
          Expanded(
            child: Tooltip(
              message: 'Pilih ayat',
              child: InkWell(
                onTap: onPick,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  child: Text(
                    'Ayat $ayah',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Ayat berikutnya',
            color: colors.primary,
            icon: const Icon(AppIcons.caretRight, size: 20),
            onPressed: ayah < count ? () => onChanged(ayah + 1) : null,
          ),
        ],
      ),
    );
  }
}

class _KitabChips extends ConsumerWidget {
  const _KitabChips();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kitabs = ref.watch(tafsirKitabsProvider).value ?? const [];
    final selected = ref.watch(tafsirKitabProvider).value;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final kitab in kitabs)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _KitabChip(
                kitab: kitab,
                isSelected: kitab.id == selected?.id,
                onSelected: () =>
                    ref.read(chosenKitabProvider.notifier).choose(kitab.id),
              ),
            ),
        ],
      ),
    );
  }
}

class _KitabChip extends StatefulWidget {
  const _KitabChip({
    required this.kitab,
    required this.isSelected,
    required this.onSelected,
  });

  final TafsirKitab kitab;
  final bool isSelected;
  final VoidCallback onSelected;

  @override
  State<_KitabChip> createState() => _KitabChipState();
}

class _KitabChipState extends State<_KitabChip> {
  @override
  void initState() {
    super.initState();
    if (widget.isSelected) _reveal();
  }

  @override
  void didUpdateWidget(_KitabChip old) {
    super.didUpdateWidget(old);
    if (widget.isSelected && !old.isSelected) _reveal();
  }

  /// Hanya menggulir baris kitab. `Scrollable.ensureVisible` ikut menggulir
  /// seluruh layar.
  void _reveal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Scrollable.of(context).position.ensureVisible(
        context.findRenderObject()!,
        alignment: 0.5,
        duration: const Duration(milliseconds: 250),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final palette = AppPalette.of(context);
    final kitab = widget.kitab;
    final name = kitab.name.replaceFirst('Tafsir ', '');

    return ChoiceChip(
      showCheckmark: false,
      avatar: Icon(
        AppIcons.bookOpen,
        size: 18,
        color: widget.isSelected ? colors.onPrimary : colors.primary,
      ),
      label: Text('$name · ${kitab.language.toUpperCase()}'),
      labelStyle: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: widget.isSelected ? colors.onPrimary : colors.onSurface,
      ),
      backgroundColor: palette.card,
      selectedColor: colors.primary,
      side: BorderSide(color: palette.border),
      shape: const StadiumBorder(),
      selected: widget.isSelected,
      onSelected: (_) => widget.onSelected(),
    );
  }
}

class _TafsirCard extends ConsumerStatefulWidget {
  const _TafsirCard({required this.surah, required this.ayah});

  final Surah surah;
  final int ayah;

  @override
  ConsumerState<_TafsirCard> createState() => _TafsirCardState();
}

class _TafsirCardState extends ConsumerState<_TafsirCard> {
  bool _isOpen = true;

  @override
  Widget build(BuildContext context) {
    final kitab = ref.watch(tafsirKitabProvider);
    final value = kitab.value;

    if (value == null) {
      return kitab.hasError
          ? _Notice(
              'Daftar kitab tafsir gagal dimuat.',
              onRetry: () => ref.invalidate(tafsirKitabsProvider),
            )
          : const Center(child: CircularProgressIndicator());
    }

    final key = (
      kitabId: value.id,
      surah: widget.surah.number,
      ayah: widget.ayah,
    );
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: _isOpen,
            child: InkWell(
              onTap: () => setState(() => _isOpen = !_isOpen),
              child: Ink(
                color: AppColors.sage.withValues(alpha: 0.18),
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Row(
                  children: [
                    const Icon(AppIcons.tafsir, color: AppColors.warning),
                    const SizedBox(width: 12),
                    Expanded(child: Text(value.name, style: text.titleMedium)),
                    AnimatedRotation(
                      turns: _isOpen ? 0 : -0.25,
                      duration: const Duration(milliseconds: 200),
                      child: Icon(
                        AppIcons.caretDown,
                        size: 20,
                        color: colors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_isOpen)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
              child: ref
                  .watch(tafsirProvider(key))
                  .when(
                    loading: () => const SizedBox(
                      height: 120,
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    error: (error, _) => _Notice(
                      error is ApiException
                          ? error.message
                          : 'Tafsir gagal dimuat.',
                      onRetry: () => ref.invalidate(tafsirProvider(key)),
                    ),
                    data: (tafsir) => tafsir == null
                        ? const _Notice(
                            'Kitab ini tidak memuat tafsir untuk ayat ini. '
                            'Coba ayat sebelumnya atau kitab lain.',
                          )
                        : _buildTafsir(tafsir),
                  ),
            ),
        ],
      ),
    );
  }

  Widget _buildTafsir(Tafsir tafsir) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (tafsir.coversManyAyahs) ...[
        Text(
          '${tafsir.ayahLabel} dibahas bersama di kitab ini.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
      ],
      TafsirPreview(tafsir),
      const SizedBox(height: 4),
      Align(
        alignment: Alignment.centerRight,
        child: TextButton.icon(
          iconAlignment: IconAlignment.end,
          icon: const Icon(AppIcons.arrowRight, size: 18),
          label: const Text('Baca lengkap'),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => TafsirReadingScreen(
                surah: widget.surah,
                ayahNumber: widget.ayah,
                tafsir: tafsir,
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

class _Notice extends StatelessWidget {
  const _Notice(this.message, {this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(message, style: Theme.of(context).textTheme.bodyMedium),
      if (onRetry case final retry?)
        TextButton.icon(
          onPressed: retry,
          icon: const Icon(AppIcons.arrowClockwise),
          label: const Text('Coba lagi'),
        )
      else
        const SizedBox(height: 8),
    ],
  );
}

/// Tombol murottal selama belum ada yang diputar.
class _PlayBar extends ConsumerWidget {
  const _PlayBar({required this.surah, required this.ayah});

  final Surah surah;
  final int ayah;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Material(
      color: AppPalette.of(context).card,
      elevation: 8,
      shadowColor: AppPalette.of(context).shadow,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Row(
            children: [
              IconButton.filled(
                tooltip: 'Putar dari ayat $ayah',
                padding: const EdgeInsets.all(12),
                icon: const Icon(AppIcons.playFill, color: Colors.white),
                onPressed: () =>
                    ref.read(quranAudioProvider.notifier).playFrom(surah, ayah),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  '${surah.nameLatin} · $ayah',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
