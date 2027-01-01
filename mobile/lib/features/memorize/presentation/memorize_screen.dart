import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/widgets/segmented_pill.dart';
import '../../quran/data/models/quran_page.dart';
import '../../quran/data/models/surah.dart';
import '../../quran/presentation/providers/quran_audio_provider.dart';
import '../../quran/presentation/providers/quran_provider.dart';
import '../../quran/presentation/widgets/mushaf_page_view.dart';
import '../../quran/presentation/widgets/mushaf_reader_page.dart';
import '../../quran/presentation/widgets/quran_message.dart';
import '../data/memorize_scope.dart';
import '../data/memorize_settings.dart';
import 'memorize_audio_provider.dart';
import 'memorize_settings_provider.dart';
import 'widgets/memorize_controls.dart';
import 'widgets/memorize_finish_sheet.dart';
import 'widgets/memorize_settings_sheet.dart';

/// Membuka mode hafalan di halaman tempat [scope] dimulai.
class MemorizeVersesScreen extends ConsumerWidget {
  const MemorizeVersesScreen({
    super.key,
    required this.scope,
    this.level = MemorizeLevel.full,
  });

  /// Bukan [MemorizeScope.page].
  final MemorizeScope scope;
  final MemorizeLevel level;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surah = scope.surah!;
    if (scope.first == 1) {
      return MemorizeScreen(
        initialPage: surah.startPage,
        scope: scope,
        level: level,
      );
    }

    final verse = ayahProvider((surah.number, scope.first));
    final ayah = ref.watch(verse);
    if (ayah.value case final ayah?) {
      return MemorizeScreen(
        initialPage: ayah.pageNumber,
        scope: scope,
        level: level,
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text('Hafalan ${surah.nameLatin}')),
      body: ayah.isLoading
          ? const Center(child: CircularProgressIndicator())
          : QuranMessage(
              icon: AppIcons.cloudSlash,
              title: 'Ayat belum dapat dibuka',
              message: 'Periksa koneksi internet, lalu coba lagi.',
              onRetry: () => ref.invalidate(
                surahChunkProvider((surah.number, ayahChunk(scope.first))),
              ),
            ),
    );
  }
}

/// Mode hafalan: mushaf yang sebagian tulisannya ditutup.
///
/// Halaman yang dibuka di sini tidak dihitung sebagai bacaan khatam dan tidak
/// mengubah "terakhir dibaca".
class MemorizeScreen extends ConsumerStatefulWidget {
  const MemorizeScreen({
    super.key,
    required this.initialPage,
    required this.scope,
    this.level = MemorizeLevel.full,
  });

  final int initialPage;
  final MemorizeScope scope;
  final MemorizeLevel level;

  @override
  ConsumerState<MemorizeScreen> createState() => _MemorizeScreenState();
}

class _MemorizeScreenState extends ConsumerState<MemorizeScreen> {
  late final _controller = PageController(initialPage: widget.initialPage - 1);
  late int _page = widget.initialPage;
  late MemorizeScope _scope = widget.scope;
  late MemorizeLevel _level = widget.level;

  /// Ayat tertutup yang sedang dibuka.
  final _opened = <Verse>{};

  /// Ayat yang pernah dibuka pada latihan ini, walau sudah ditutup lagi.
  final _helped = <Verse>{};
  Verse? _lastOpened;

  @override
  void initState() {
    super.initState();
    // Murottal biasa bisa masih terdengar dari layar sebelumnya. Ditutup
    // setelah layar ini tersusun, karena provider tidak boleh diubah sekarang.
    final murottal = ref.read(quranAudioProvider.notifier);
    if (ref.read(quranAudioProvider) != null) {
      unawaited(Future.microtask(murottal.close));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _restart({MemorizeLevel? level, MemorizeScope? scope}) => setState(() {
    _level = level ?? _level;
    _scope = scope ?? _scope;
    _opened.clear();
    _helped.clear();
    _lastOpened = null;
  });

  /// Bacaan qari dihentikan, supaya pengguna mengingat sendiri.
  void _selectLevel(MemorizeLevel level) {
    if (level == _level) return;
    _stopAudio();
    _restart(level: level);
  }

  void _stopAudio() {
    if (ref.read(memorizeAudioProvider) == null) return;
    unawaited(ref.read(memorizeAudioProvider.notifier).close());
  }

  void _selectScope(MemorizeScope scope) {
    if (scope == _scope) return;
    _stopAudio();
    _restart(scope: scope);
  }

  void _onWordTap(MushafWord word) {
    final verse = word.verse;
    if (!_scope.contains(verse)) return;
    if (_level == MemorizeLevel.full) return _play(from: verse);

    final page = ref.read(mushafPageProvider(word.pageNumber)).value;
    // Ayat awal memang terlihat, jadi tidak ada yang dibuka.
    if (_level == MemorizeLevel.firstAyah &&
        page != null &&
        _scope.firstOn(page) == verse) {
      return;
    }
    setState(() {
      if (_opened.remove(verse)) {
        if (_lastOpened == verse) _lastOpened = null;
      } else {
        _opened.add(verse);
        _helped.add(verse);
        _lastOpened = verse;
      }
    });
  }

  void _play({Verse? from}) {
    final page = ref.read(mushafPageProvider(_page)).value;
    final verses = _scope.versesOn(page);
    final start =
        from ?? (page == null ? null : _scope.firstOn(page)) ?? verses.first;
    unawaited(ref.read(memorizeAudioProvider.notifier).play(verses, start));
  }

  void _onPlayPressed() {
    final audio = ref.read(memorizeAudioProvider);
    if (audio == null) return _play();
    unawaited(ref.read(memorizeAudioProvider.notifier).toggle());
  }

  /// Membalik halaman saat bacaan berpindah ke halaman sebelah.
  void _onAudioChanged(MemorizeAudio? previous, MemorizeAudio? next) {
    if (next?.phase == MemorizeAudioPhase.failed &&
        previous?.phase != MemorizeAudioPhase.failed) {
      _showMessage(next!.error!);
    }
    if (previous == null || next == null || previous.verse == next.verse) {
      return;
    }
    if (!_hasVerse(_page, previous.verse) || _hasVerse(_page, next.verse)) {
      return;
    }
    for (final step in [1, -1]) {
      if (_hasVerse(_page + step, next.verse)) {
        _controller.animateToPage(
          _page - 1 + step,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
        );
        return;
      }
    }
  }

  bool _hasVerse(int page, Verse verse) =>
      page >= 1 &&
      page <= MushafPage.totalPages &&
      (ref
              .read(mushafPageProvider(page))
              .value
              ?.words
              .any((word) => word.verse == verse) ??
          false);

  void _showMessage(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  void _openSettings() {
    final page = ref.read(mushafPageProvider(_page)).value;
    final surahs = ref.read(surahListProvider).value ?? const <Surah>[];
    final numbers = {
      ?widget.scope.surah?.number,
      for (final word in page?.words ?? const <MushafWord>[]) word.surahNumber,
    };

    showMemorizeSettings(
      context,
      scopes: [
        if (widget.scope.isPortion) widget.scope,
        for (final surah in surahs)
          if (numbers.contains(surah.number)) MemorizeScope.surah(surah),
        const MemorizeScope.page(),
      ],
      selected: _scope,
      onScope: _selectScope,
    );
  }

  Future<void> _finish() async {
    final page = ref.read(mushafPageProvider(_page)).value;
    final verses = _scope.versesOn(page);
    if (verses.isEmpty) return;

    final audio = ref.read(memorizeAudioProvider);
    if (audio != null) {
      await ref.read(memorizeAudioProvider.notifier).close();
      if (!mounted) return;
    }

    final result = await showMemorizeFinish(
      context,
      verses: verses,
      helped: _helped,
      // Di bagian yang panjang, pengguna memilih sendiri ayatnya.
      preselects: _scope.isPortion && _level != MemorizeLevel.full,
      reviewable: _scope.isPage || _scope.isPortion ? null : _scope.surah,
    );
    if (!mounted) return;

    switch (result) {
      case MemorizeSaved(:final message):
        _showMessage(message);
        Navigator.pop(context);
      case MemorizeRepeat(:final from):
        _restart(level: MemorizeLevel.full);
        _play(from: from);
      case null:
        return;
    }
  }

  MushafVeil _veil(MushafPage page, MemorizeSettings settings, Verse? playing) {
    final first = _scope.firstOn(page);
    return MushafVeil(
      focus: playing != null && page.words.any((word) => word.verse == playing)
          ? playing
          : first,
      hides: (word) => isWordHidden(
        word,
        level: _level,
        scope: _scope,
        hintWords: settings.hintWords,
        firstVerse: first,
        opened: _opened,
      ),
      isInScope: (word) => _scope.contains(word.verse),
      isSurahInScope: _scope.containsSurah,
      markOf: (word) => word.verse == playing
          ? AppColors.sage.withValues(alpha: 0.4)
          : _helped.contains(word.verse)
          ? AppColors.softGold.withValues(alpha: 0.5)
          : null,
    );
  }

  String _subtitle(MemorizeAudio? audio, MemorizeSettings settings) {
    if (audio != null) {
      final ayah = audio.verse.$2;
      switch (audio.phase) {
        case MemorizeAudioPhase.loading:
          return 'Menyiapkan audio…';
        case MemorizeAudioPhase.echo:
          return 'Giliran Anda menirukan ayat $ayah';
        case MemorizeAudioPhase.playing || MemorizeAudioPhase.paused:
          return settings.repeats == MemorizeSettings.endless
              ? 'Ayat $ayah, bacaan ke-${audio.round}'
              : 'Ayat $ayah, ke-${audio.round} dari ${settings.repeats}';
        case MemorizeAudioPhase.failed:
          break;
      }
    }
    if (_helped.isNotEmpty) return '${_helped.length} ayat dibuka';
    return switch (_level) {
      MemorizeLevel.full => 'Dengarkan dan tirukan',
      MemorizeLevel.firstAyah => 'Lanjutkan dari ayat pertama',
      _ => 'Baca dari ingatan, ketuk ayat jika lupa',
    };
  }

  @override
  Widget build(BuildContext context) {
    final settings =
        ref.watch(memorizeSettingsProvider).value ?? const MemorizeSettings();
    final audio = ref.watch(memorizeAudioProvider);
    ref.listen<MemorizeAudio?>(memorizeAudioProvider, _onAudioChanged);
    final playing = switch (audio?.phase) {
      null || MemorizeAudioPhase.failed => null,
      _ => audio!.verse,
    };

    return Scaffold(
      backgroundColor: AppColors.warmIvory,
      appBar: AppBar(
        centerTitle: true,
        leading: IconButton(
          tooltip: 'Tutup mode hafalan',
          icon: const Icon(AppIcons.x),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Column(
          children: [
            Text('Hafalan ${_scope.surah?.nameLatin ?? 'halaman $_page'}'),
            Text(
              _subtitle(audio, settings),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Pengaturan hafalan',
            icon: const Icon(AppIcons.gear),
            onPressed: _openSettings,
          ),
          const SizedBox(width: 4),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 10,
            children: [
              if (settings.showsTranslation && _level != MemorizeLevel.full)
                OpenedTranslation(verse: _lastOpened),
              SegmentedPill(
                labels: [for (final level in MemorizeLevel.values) level.label],
                selected: _level.index,
                onSelected: (index) =>
                    _selectLevel(MemorizeLevel.values[index]),
              ),
              MemorizeControls(
                phase: audio?.phase,
                repeats: settings.repeats,
                onPlay: _onPlayPressed,
                onFinish: _finish,
              ),
            ],
          ),
        ),
      ),
      body: SafeArea(
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: PageView.builder(
            controller: _controller,
            allowImplicitScrolling: true,
            itemCount: MushafPage.totalPages,
            onPageChanged: (index) {
              setState(() => _page = index + 1);
              // Halaman lain adalah latihan lain.
              if (_scope.isPage) _restart();
            },
            itemBuilder: (context, index) => MushafReaderPage(
              number: index + 1,
              onVerseTap: _onWordTap,
              veil: (page) => _veil(page, settings, playing),
            ),
          ),
        ),
      ),
    );
  }
}
