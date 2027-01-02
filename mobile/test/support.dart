import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:salima/core/account/google_identity.dart';
import 'package:salima/core/network/api_client.dart';
import 'package:salima/core/network/api_exception.dart';
import 'package:salima/core/network/network_status.dart';
import 'package:salima/core/storage/json_cache.dart';
import 'package:salima/core/storage/secure_store.dart';
import 'package:salima/features/intro/intro_store.dart';
import 'package:salima/features/prayer/data/repositories/device_location.dart';
import 'package:salima/features/prayer/data/repositories/prayer_city_finder.dart';
import 'package:salima/features/quran/data/repositories/mushaf_font_loader.dart';
import 'package:salima/features/quran/data/models/recitation_download.dart';
import 'package:salima/features/quran/data/repositories/quran_audio_engine.dart';
import 'package:salima/features/quran/data/repositories/recitation_store.dart';
import 'package:salima/features/quran/data/repositories/translation_voice.dart';

Object? readFixture(String name) =>
    jsonDecode(File('test/fixtures/$name.json').readAsStringSync());

class MemoryCache implements JsonCache {
  final entries = <String, CachedJson>{};

  @override
  Future<CachedJson?> read(String key) async => entries[key];

  @override
  Future<void> write(String key, Map<String, dynamic> data) async =>
      entries[key] = CachedJson(data, DateTime.now());
}

class MemorySecureStore implements SecureStore {
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}

/// Backend Salima tiruan dengan data asli dari provider.
class FakeBackend implements HttpClientAdapter {
  final chapters = readFixture('chapters');
  final pages = readFixture('pages')! as Map<String, dynamic>;
  final chapterVerses = readFixture('chapter_verses')! as Map<String, dynamic>;
  final tafsirs = readFixture('tafsirs')! as Map<String, dynamic>;
  final kingFahad = readFixture('translation_134')! as Map<String, dynamic>;
  final requests = <String>[];

  /// Parameter setiap permintaan ke `/quran/search`.
  final searches = <Map<String, dynamic>>[];

  bool offline = false;
  bool sendsFonts = true;
  final failing = <String, (int, Object)>{};

  /// Bookmark per token, termasuk yang sudah dihapus.
  final accounts = <String, Map<String, Map<String, dynamic>>>{};
  int _accountsCreated = 0;

  /// Token akun Google di server ini, per ID token.
  final googleAccounts = <String, String>{};

  /// Posisi baca per token.
  final lastReads = <String, Map<String, dynamic>>{};

  /// Progres mengaji per token: tanda dan target.
  final progress =
      <String, ({Map<String, Map> marks, Map<String, Map> targets})>{};

  /// Jam server. Waktu dari HP yang lebih maju dibatasi ke sini.
  String serverTime = '2100-01-01T00:00:00.000Z';

  /// Dipanggil setelah data pengguna diterima, sebelum dijawab.
  Future<void> Function()? beforeSyncReply;

  Set<String> bookmarksOf(String token) => {
    for (final MapEntry(:key, :value) in accounts[token]!.entries)
      if (value['deleted'] != true) key,
  };

  late final client = ApiClient(
    dio: Dio(BaseOptions(baseUrl: 'http://salima.test/api/v1'))
      ..httpClientAdapter = this,
  );

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (offline) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'offline',
      );
    }

    final path = options.path;
    requests.add(path);

    final (status, body) =
        failing[path] ??
        await _accountReply(options) ??
        _missingTafsir(path) ??
        (
          200,
          {
            'success': true,
            'data': _data(options),
            if (sendsFonts && path.startsWith('/quran/pages/'))
              'mushaf': {
                'font': {
                  'format': 'ttf',
                  'url': 'https://cdn.test/p${path.split('/').last}.ttf',
                  'attribution': 'Quran fonts provided by Quran Foundation.',
                },
              },
          },
        );

    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        'content-type': ['application/json'],
      },
    );
  }

  Future<(int, Object)?> _accountReply(RequestOptions options) async {
    if (options.path == '/auth/guest') {
      final token = 'token-${++_accountsCreated}';
      accounts[token] = {};
      return (
        201,
        {
          'success': true,
          'data': {'token': token},
        },
      );
    }
    final header = options.headers['Authorization'] as String? ?? '';
    final token = header.replaceFirst('Bearer ', '');

    if (options.path == '/auth/google') {
      if (options.method == 'GET') {
        return (
          200,
          {
            'success': true,
            'data': {'client_id': 'web-client'},
          },
        );
      }
      return (200, _signInWithGoogle(token, (options.data as Map)['id_token']));
    }
    if (options.path == '/auth/logout' && accounts.containsKey(token)) {
      // Data akun tetap ada, hanya tokennya yang dicabut.
      _signedOut[token] = accounts.remove(token)!;
      return (200, {'success': true, 'data': null});
    }
    if (options.path == '/me' && accounts.containsKey(token)) {
      assert(options.method == 'DELETE');
      accounts.remove(token);
      lastReads.remove(token);
      googleAccounts.removeWhere((_, owner) => owner == token);
      return (200, {'success': true, 'data': null});
    }
    if (!options.path.startsWith('/me') && options.path != '/auth/logout') {
      return null;
    }

    final bookmarks = accounts[token];
    if (bookmarks == null) {
      return (
        401,
        {'success': false, 'message': 'Token tidak ada atau tidak berlaku.'},
      );
    }

    if (options.path == '/me/quran/last-read') {
      if (options.method == 'PUT') _saveLastRead(token, options.data as Map);
      final reply = lastReads[token];
      await beforeSyncReply?.call();
      return (200, {'success': true, 'data': reply});
    }

    if (options.path == '/me/quran/progress/sync') {
      final reply = _syncProgress(token, options.data as Map);
      await beforeSyncReply?.call();
      return (200, {'success': true, 'data': reply});
    }

    final changes = (options.data as Map)['changes'] as List;
    if (changes.length > 500) return (422, {'success': false});

    for (final change in changes.cast<Map<String, dynamic>>()) {
      final key = change['verse_key'] as String;
      final time = change['updated_at'] as String;
      final known = bookmarks[key]?['updated_at'] as String?;
      // Yang terbaru menang, seperti di backend.
      if (known == null || time.compareTo(known) >= 0) bookmarks[key] = change;
    }

    final reply = [
      for (final MapEntry(:key, :value) in bookmarks.entries)
        if (value['deleted'] != true)
          {'verse_key': key, 'updated_at': value['updated_at']},
    ];
    await beforeSyncReply?.call();
    return (200, {'success': true, 'data': reply});
  }

  Object _syncProgress(String token, Map<dynamic, dynamic> data) {
    String clamp(String time) =>
        time.compareTo(serverTime) > 0 ? serverTime : time;
    bool isNewer(Map? known, String time) =>
        known == null || time.compareTo(known['updated_at'] as String) >= 0;

    final changes = (data['changes'] as List).cast<Map>();
    assert(changes.length <= 500);
    final (:marks, :targets) = progress.putIfAbsent(
      token,
      () => (marks: {}, targets: {}),
    );
    for (final change in changes) {
      final key = '${change['kind']}:${change['group']}:${change['item']}';
      final time = clamp(change['updated_at'] as String);
      if (isNewer(marks[key], time)) {
        marks[key] = {...change, 'updated_at': time};
      }
    }
    for (final MapEntry(:key, :value)
        in (data['targets'] as Map? ?? {}).entries) {
      final time = clamp((value as Map)['updated_at'] as String);
      if (isNewer(targets[key], time)) {
        targets[key as String] = {...value, 'updated_at': time};
      }
    }

    final shown = [
      for (final mark in marks.values)
        if (mark['marked'] == true) mark,
    ];
    return {
      for (final kind in ['khatam', 'tahfidz', 'murajaah'])
        kind: [
          for (final group in {
            for (final mark in shown)
              if (mark['kind'] == kind) mark['group'] as int,
          })
            {
              'group': group,
              'days': [
                for (final mark in shown)
                  if (mark['kind'] == kind && mark['group'] == group)
                    {
                      'date': mark['date'],
                      'items': [mark['item']],
                    },
              ],
            },
        ],
      'targets': {'khatam': targets['khatam'], 'tahfidz': targets['tahfidz']},
      'latest_at': shown.isEmpty
          ? null
          : shown
                .map((mark) => mark['updated_at'] as String)
                .reduce((a, b) => a.compareTo(b) > 0 ? a : b),
    };
  }

  final _signedOut = <String, Map<String, Map<String, dynamic>>>{};

  Object _signInWithGoogle(String guestToken, String idToken) {
    final known = googleAccounts[idToken];
    final token = 'google-${++_accountsCreated}';
    final guest = accounts.remove(guestToken);
    accounts[token] = {
      ...?guest,
      if (known != null) ...?(accounts.remove(known) ?? _signedOut[known]),
    };
    // Akun tamu dilebur ke akun Google, jadi tidak ada posisi yang tertinggal.
    final guestPosition = lastReads.remove(guestToken);
    final guestProgress = progress.remove(guestToken);
    if (progress.remove(known) ?? guestProgress case final moved?) {
      progress[token] = moved;
    }
    if (lastReads[known] ?? guestPosition case final position?) {
      lastReads[token] = position;
    }
    googleAccounts[idToken] = token;

    return {
      'success': true,
      'data': {
        'token': token,
        'user': {
          'id': 1,
          'is_guest': false,
          'name': 'Budi',
          'email': 'budi@gmail.com',
        },
      },
    };
  }

  void _saveLastRead(String token, Map<dynamic, dynamic> change) {
    var time = change['updated_at'] as String;
    if (time.compareTo(serverTime) > 0) time = serverTime;
    final known = lastReads[token]?['updated_at'] as String?;
    if (known != null && time.compareTo(known) < 0) return;

    final key = change['verse_key'] as String;
    final [chapter, verse] = key.split(':').map(int.parse).toList();
    lastReads[token] = {
      'verse_key': key,
      'chapter_id': chapter,
      'verse_number': verse,
      'page_number': change['page_number'],
      'updated_at': time,
    };
  }

  static final _tafsirPath = RegExp(r'^/quran/tafsirs/(.+)/verses/(.+)$');

  Object? _tafsir(String path) {
    final match = _tafsirPath.firstMatch(path);
    return match == null
        ? null
        : (tafsirs['verses'] as Map)['${match[1]}/${match[2]}'];
  }

  (int, Object)? _missingTafsir(String path) =>
      _tafsirPath.hasMatch(path) && _tafsir(path) == null
      ? (404, {'success': false, 'message': 'Tafsir belum tersedia.'})
      : null;

  /// Arti kata per ayat untuk bacaan surah. Null berarti kata itu disembunyikan.
  final wordMeanings = <String, List<String?>>{};

  Map<String, dynamic> _chapterWords(String surah) => {
    'verses': [
      for (final MapEntry(:key, :value) in wordMeanings.entries)
        if (key.startsWith('$surah:'))
          {
            'verse_key': key,
            'words': [
              for (final (index, meaning) in value.indexed)
                {
                  'position': index + 1,
                  'meaning': meaning,
                  'is_meaning_hidden': meaning == null,
                },
            ],
          },
    ],
  };

  static final _chapterWordsPath = RegExp(
    r'^/quran/verses/by-chapter/(\d+)/words$',
  );

  static final _wordsPath = RegExp(r'^/quran/verses/(.+)/words$');

  /// Kata per ayat, dalam bentuk jawaban backend.
  final verseWords = <String, List<Map<String, dynamic>>>{};

  static final _relatedPath = RegExp(
    r'^/quran/verses/(.+)/words/(\d+)/related$',
  );

  /// Kata seakar per `surah:ayat:kata` (`root`) dan yang sebentuk (`form`).
  final relatedWords = <String, Map<String, List<Map<String, dynamic>>>>{};

  Map<String, dynamic> _related(String key, Map<String, dynamic> params) {
    final lists = relatedWords[key]!;
    final skipped = (params['page'] as int) - 1;
    final perPage = params['per_page'] as int;

    return {
      'counts': {
        for (final MapEntry(:key, :value) in lists.entries) key: value.length,
      },
      'words': lists[params['match']]!
          .skip(skipped * perPage)
          .take(perPage)
          .toList(),
    };
  }

  Object? _data(RequestOptions options) {
    if (_relatedPath.firstMatch(options.path) case final match?) {
      return _related('${match[1]}:${match[2]}', options.queryParameters);
    }
    if (_chapterWordsPath.firstMatch(options.path) case final match?) {
      return _chapterWords(match[1]!);
    }
    if (_wordsPath.firstMatch(options.path) case final match?) {
      return {'verse_key': match[1], 'words': verseWords[match[1]] ?? []};
    }
    final id = options.path.split('/').last;

    if (options.path == '/quran/chapters') return chapters;
    if (options.path == '/quran/tafsirs') {
      return {'tafsirs': tafsirs['tafsirs']};
    }
    if (_tafsir(options.path) case final tafsir?) return tafsir;
    if (options.path.startsWith('/quran/pages/')) {
      return {'verses': pages[id] ?? []};
    }

    if (options.path == '/quran/resources/recitations') {
      return {'recitations': reciters};
    }
    if (options.path.startsWith('/quran/recitations/')) {
      final [_, _, _, reciter, _, surah, kind] = options.path.split('/');
      return recitationJson(
        int.parse(surah),
        reciter: int.parse(reciter),
        // Unduhan memuat semua ayat, juga untuk surah pendek.
        count: kind == 'downloads' ? 7 : null,
      );
    }

    if (options.path == '/quran/search') return _search(options);

    // /quran/verses/by-chapter/{id}, dengan paginasi seperti backend.
    final verses = chapterVerses[id] as List? ?? [];
    final perPage = options.queryParameters['per_page'] as int;
    final page = options.queryParameters['page'] as int;
    return {
      'verses': [
        for (final verse in verses.skip((page - 1) * perPage).take(perPage))
          _translated(
            verse as Map<String, dynamic>,
            options.queryParameters['translations'] as String,
          ),
      ],
    };
  }

  /// Fixture memuat terjemahan 33. Teks 134 hanya ada untuk sebagian ayat.
  Map<String, dynamic> _translated(Map<String, dynamic> verse, String id) => {
    ...verse,
    if (id == '134')
      'translations': [
        if (kingFahad[verse['verse_key']] case final text?)
          {'resource_id': 134, 'text': text},
      ],
  };

  /// Pencarian sederhana di fixture, dalam bentuk jawaban backend. Seperti di
  /// PRELIVE, indeksnya hanya memuat surah 1 dan 2.
  Map<String, dynamic> _search(RequestOptions options) {
    final params = options.queryParameters;
    final query = params['q'] as String;
    searches.add(params);
    final isArabic = RegExp(
      r'\p{Script=Arabic}',
      unicode: true,
    ).hasMatch(query);
    final isKey = RegExp(r'^\d+:\d+$').hasMatch(query);

    final found = [
      for (final verse in chapterVerses.values.expand((v) => v as List))
        if (_searchRow(verse as Map<String, dynamic>) case final row
            when (params['chapter'] ?? row['chapter_id']) ==
                    row['chapter_id'] &&
                (isKey
                    ? row['verse_key'] == query
                    : isArabic
                    ? (row['text_qpc_hafs'] as String).contains(query)
                    : ((row['translation'] as Map)['text'] as String)
                          .toLowerCase()
                          .contains(query.toLowerCase())))
          row,
    ];
    final page = params['page'] as int;
    final perPage = params['per_page'] as int;

    return {
      'query': query,
      'match_type': isKey
          ? 'verse_key'
          : isArabic
          ? 'arabic'
          : 'translation',
      'chapters': <Object>[],
      'verses': found.skip((page - 1) * perPage).take(perPage).toList(),
      'pagination': {
        'per_page': perPage,
        'current_page': page,
        'next_page': page * perPage < found.length ? page + 1 : null,
        'total_pages': found.isEmpty ? 1 : (found.length / perPage).ceil(),
        'total_records': found.length,
      },
      'index': {
        'sync_status': 'partial',
        'chapters_count': 114,
        'synced_chapters_count': 2,
        'synced_verses_count': 293,
      },
    };
  }

  static Map<String, dynamic> _searchRow(Map<String, dynamic> verse) {
    final key = verse['verse_key'] as String;
    final [chapter, number] = key.split(':').map(int.parse).toList();
    final words = (verse['words'] as List).cast<Map<String, dynamic>>();
    final html = ((verse['translations'] as List).first as Map)['text'];

    return {
      'verse_key': key,
      'chapter_id': chapter,
      'verse_number': number,
      'page_number': words.first['v2_page'],
      'text_qpc_hafs': words.map((word) => word['text_qpc_hafs']).join(' '),
      'translation': {
        'resource_id': 134,
        'text': (html as String).replaceAll(RegExp('<sup.*?</sup>'), ''),
      },
    };
  }

  @override
  void close({bool force = false}) {}
}

/// Tanpa unduhan: hanya font halaman 1 yang ada, sisanya memakai cadangan.
class BundledFontsOnly extends MushafFontLoader {
  final requested = <int, String?>{};

  @override
  Future<String?> load(int page, String? url) {
    requested[page] = url;
    return super.load(page, null);
  }
}

/// Sebagian katalog `resources/recitations` di PRODUCTION, 30 Desember 2026.
const reciters = [
  {'id': 7, 'reciter_name': 'Mishari Rashid al-`Afasy', 'style': null},
  {'id': 8, 'reciter_name': 'Mohamed Siddiq al-Minshawi', 'style': 'Mujawwad'},
  {'id': 9, 'reciter_name': 'Mohamed Siddiq al-Minshawi', 'style': 'Murattal'},
  {'id': 6, 'reciter_name': 'Mahmoud Khalil Al-Husary', 'style': null},
];

class FakeNetwork extends NetworkStatus {
  bool wifi = true;

  @override
  Future<bool> isOnWifi() async => wifi;
}

/// Unduhan murottal di memori, 1 MB per ayat.
class MemoryRecitationStore extends RecitationStore {
  static const ayahSize = 1024 * 1024;

  final saved = <DownloadKey, RecitationDownload>{};
  final audio = <(DownloadKey, int), String>{};
  final fetched = <String>[];

  /// Dipanggil sebelum setiap ayat disimpan.
  Future<void> Function(String url)? onFetch;

  @override
  Future<List<RecitationDownload>> readAll() async => saved.values.toList();

  @override
  Future<void> save(RecitationDownload item) async => saved[item.key] = item;

  @override
  Future<int> fetch(
    DownloadKey key,
    int ayah,
    String url, {
    required CancelToken cancelToken,
  }) async {
    await onFetch?.call(url);
    if (cancelToken.cancelError case final error?) throw error;
    fetched.add(url);
    audio[(key, ayah)] = url;
    return ayahSize;
  }

  @override
  Future<int> size(DownloadKey key, int ayah) async =>
      audio.containsKey((key, ayah)) ? ayahSize : 0;

  @override
  Future<void> deleteAyah(DownloadKey key, int ayah) async =>
      audio.remove((key, ayah));

  @override
  Future<void> delete(DownloadKey key) async {
    saved.remove(key);
    audio.removeWhere((entry, _) => entry.$1 == key);
  }

  @override
  Future<Map<int, String>?> playlist(RecitationDownload item) async => {
    for (final ayah in item.files.keys.toList()..sort())
      ayah: 'file:///murottal/${item.reciter.id}/${item.surahNumber}/$ayah.mp3',
  };
}

/// Bentuk jawaban `/quran/recitations/7/chapters/{surah}/verses`.
Map<String, dynamic> recitationJson(int surah, {int reciter = 7, int? count}) {
  String pad(int number) => '$number'.padLeft(3, '0');
  final folder = reciter == 7 ? 'Alafasy' : 'qari$reciter';
  count ??= switch (surah) {
    1 => 7,
    112 => 4,
    113 => 5,
    114 => 6,
    _ => 12,
  };

  return {
    'reciter': {
      'id': reciter,
      'name': 'Mishari Rashid al-`Afasy',
      'style': null,
    },
    'chapter': surah,
    'verses': [
      for (var ayah = 1; ayah <= count; ayah++)
        {
          'verse_key': '$surah:$ayah',
          'audio_url':
              'https://audio.test/$folder/mp3/${pad(surah)}${pad(ayah)}.mp3',
          'format': 'mp3',
          'duration_ms': 6000,
          'segments': <Object>[],
        },
    ],
  };
}

/// Pemutar tiruan: audio hanya berpindah jika pengujian memintanya.
class FakeAudioEngine implements QuranAudioEngine {
  final _controller = StreamController<AudioSnapshot>.broadcast(sync: true);

  List<String> urls = const [];
  int index = 0;
  bool playing = false;
  bool repeatOne = false;
  int opened = 0;
  Object? openError;
  Completer<void>? opening;

  @override
  Duration? duration;

  /// Nama berkas yang sedang diputar, misalnya `002001`.
  String get current => urls[index].split('/').last.replaceFirst('.mp3', '');

  void _emit({bool completed = false, bool failed = false}) => _controller.add(
    AudioSnapshot(
      index: index,
      playing: playing,
      completed: completed,
      failed: failed,
    ),
  );

  bool _ended = false;

  void finishAyah() {
    if (repeatOne) return _emit();
    if (index == urls.length - 1) {
      _ended = true;
      return _emit(completed: true);
    }
    index++;
    _emit();
  }

  void breakConnection() => _emit(failed: true);

  @override
  Stream<AudioSnapshot> get snapshots => _controller.stream;

  @override
  Future<void> open(List<String> urls, {required int index}) async {
    opened++;
    await opening?.future;
    if (openError case final error?) throw error;
    this.urls = urls;
    this.index = index;
    _ended = false;
    _emit();
  }

  @override
  Future<void> append(List<String> urls) async {
    this.urls = [...this.urls, ...urls];
    if (!_ended) return;
    _ended = false;
    index++;
    _emit();
  }

  @override
  Future<void> play() async {
    playing = true;
    _emit();
  }

  @override
  Future<void> pause() async {
    playing = false;
    _emit();
  }

  @override
  Future<void> seekTo(int index) async {
    this.index = index;
    _emit();
  }

  @override
  Future<void> setRepeatOne(bool enabled) async => repeatOne = enabled;

  @override
  Future<void> stop() async => playing = false;

  @override
  Future<void> dispose() => _controller.close();
}

/// Audio terjemahan tiruan.
class FakeTranslationVoice extends TranslationVoice {
  Object? error;

  /// Terisi jika unduhan belum boleh selesai.
  Completer<void>? fetching;
  final files = <String>{};
  final fetched = <String>[];

  @override
  Future<String> fetch(int surah, int ayah) async {
    await fetching?.future;
    if (error case final error?) throw error;
    fetched.add('$surah:$ayah');
    final uri = 'file:///terjemahan/${surah}_$ayah.ogg';
    files.add(uri);
    return uri;
  }

  @override
  Future<void> discard(String uri) async => files.remove(uri);

  @override
  Future<void> clear() async => files.clear();
}

/// Pilihan akun Google tiruan.
class FakeGoogleIdentity extends GoogleIdentity {
  String? idToken = 'id-budi';
  Uint8List? photo;
  final clientIds = <String>[];

  /// Dipanggil saat pilihan akun terbuka.
  Future<void> Function()? whileChoosing;

  @override
  Future<GoogleLogin> requestLogin(String clientId) async {
    clientIds.add(clientId);
    await whileChoosing?.call();
    if (idToken case final token?) return (idToken: token, photo: photo);
    throw const ApiException('Login Google dibatalkan.');
  }
}

class MemoryIntroStore implements IntroStore {
  MemoryIntroStore({this.done = true});

  bool done;

  @override
  Future<bool> isDone() async => done;

  @override
  Future<void> markDone() async => done = true;
}

/// Lokasi HP tiruan. Bawaannya izin ditolak.
class FakeDeviceLocation extends DeviceLocation {
  Coordinates? at;
  LocationIssue? issue;
  final asked = <bool>[];
  int settingsOpened = 0;

  @override
  Future<Coordinates> current({required bool ask}) async {
    asked.add(ask);
    final at = this.at;
    if (issue != null || at == null) {
      throw LocationException(issue ?? LocationIssue.denied);
    }
    return at;
  }

  @override
  Future<void> openAppSettings() async => settingsOpened++;

  @override
  Future<void> openLocationSettings() async => settingsOpened++;
}
