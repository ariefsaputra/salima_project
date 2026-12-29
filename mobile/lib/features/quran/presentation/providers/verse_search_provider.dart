import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/verse_search.dart';
import 'quran_provider.dart';

/// Tanpa percobaan ulang otomatis: permintaan server dibatasi per menit, dan
/// layar pencarian punya tombol "Coba lagi".
final verseSearchProvider = FutureProvider.autoDispose
    .family<VerseSearchResult, VerseSearchRequest>(
      (ref, request) =>
          ref.watch(quranRepositoryProvider).searchVerses(request),
      retry: (_, _) => null,
    );
