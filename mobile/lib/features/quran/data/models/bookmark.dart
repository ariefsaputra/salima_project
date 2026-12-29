/// Satu ayat yang disimpan, atau catatan bahwa ayat itu baru saja dihapus.
class Bookmark {
  const Bookmark({
    required this.surahNumber,
    required this.ayahNumber,
    required this.updatedAt,
    this.pageNumber,
    this.isDeleted = false,
    this.isSynced = false,
  });

  final int surahNumber;
  final int ayahNumber;

  /// Halaman mushaf 604. Null jika bookmark ini datang dari server, yang hanya
  /// menyimpan ayatnya.
  final int? pageNumber;

  /// UTC, dengan ketelitian milidetik seperti di server.
  final DateTime updatedAt;

  /// Tetap disimpan di HP sampai server tahu ayat ini dihapus.
  final bool isDeleted;
  final bool isSynced;

  String get verseKey => '$surahNumber:$ayahNumber';

  Map<String, dynamic> toJson() => {
    'verse_key': verseKey,
    'page_number': pageNumber,
    'updated_at': updatedAt.toIso8601String(),
    'deleted': isDeleted,
    'synced': isSynced,
  };

  /// Membaca bentuk dari [toJson] maupun dari server.
  factory Bookmark.fromJson(Map<String, dynamic> json, {bool? isSynced}) {
    final key = (json['verse_key'] as String).split(':').map(int.parse);

    return Bookmark(
      surahNumber: key.first,
      ayahNumber: key.last,
      pageNumber: json['page_number'] as int?,
      updatedAt: DateTime.parse(json['updated_at'] as String).toUtc(),
      isDeleted: json['deleted'] as bool? ?? false,
      isSynced: isSynced ?? json['synced'] as bool? ?? false,
    );
  }

  Bookmark copyWith({int? pageNumber, bool? isSynced}) => Bookmark(
    surahNumber: surahNumber,
    ayahNumber: ayahNumber,
    pageNumber: pageNumber ?? this.pageNumber,
    updatedAt: updatedAt,
    isDeleted: isDeleted,
    isSynced: isSynced ?? this.isSynced,
  );
}

/// Seluruh bookmark di HP, termasuk perubahan yang belum sampai ke server.
class BookmarkCollection {
  BookmarkCollection({
    this.accountKey,
    this.syncFailed = false,
    Iterable<Bookmark> entries = const [],
  }) : _entries = {for (final entry in entries) entry.verseKey: entry};

  /// Akun tempat bookmark ini terakhir disinkronkan.
  final String? accountKey;

  /// Tidak disimpan: hanya keterangan untuk layar.
  final bool syncFailed;

  final Map<String, Bookmark> _entries;

  /// Yang ditampilkan ke pengguna, terbaru lebih dulu.
  late final List<Bookmark> items =
      _entries.values.where((entry) => !entry.isDeleted).toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

  late final Set<String> verseKeys = {for (final item in items) item.verseKey};

  late final List<Bookmark> pending = _entries.values
      .where((entry) => !entry.isSynced)
      .toList();

  BookmarkCollection withSyncFailed(bool value) => BookmarkCollection(
    accountKey: accountKey,
    syncFailed: value,
    entries: _entries.values,
  );

  BookmarkCollection withChange({
    required int surahNumber,
    required int ayahNumber,
    required int? pageNumber,
    required bool isDeleted,
    required DateTime now,
  }) {
    final previous = _entries['$surahNumber:$ayahNumber'];
    var updatedAt = DateTime.fromMillisecondsSinceEpoch(
      now.millisecondsSinceEpoch,
      isUtc: true,
    );

    // Jam HP bisa dimundurkan, padahal server memenangkan waktu terbaru.
    if (previous != null && !updatedAt.isAfter(previous.updatedAt)) {
      updatedAt = previous.updatedAt.add(const Duration(milliseconds: 1));
    }

    return BookmarkCollection(
      accountKey: accountKey,
      syncFailed: syncFailed,
      entries: [
        ..._entries.values,
        Bookmark(
          surahNumber: surahNumber,
          ayahNumber: ayahNumber,
          pageNumber: pageNumber ?? previous?.pageNumber,
          updatedAt: updatedAt,
          isDeleted: isDeleted,
        ),
      ],
    );
  }

  /// Untuk akun yang belum mengenal bookmark ini, semuanya perlu dikirim lagi.
  BookmarkCollection movedTo(String accountKey) => BookmarkCollection(
    accountKey: accountKey,
    entries: items.map((item) => item.copyWith(isSynced: false)),
  );

  /// Mengganti isi dengan daftar [server], kecuali perubahan yang dibuat
  /// setelah [sent] dikirim.
  BookmarkCollection merged({
    required List<Bookmark> sent,
    required List<Bookmark> server,
  }) {
    final sentAt = {for (final item in sent) item.verseKey: item.updatedAt};

    return BookmarkCollection(
      accountKey: accountKey,
      entries: [
        for (final item in server)
          item.copyWith(pageNumber: _entries[item.verseKey]?.pageNumber),
        for (final item in pending)
          if (sentAt[item.verseKey] != item.updatedAt) item,
      ],
    );
  }

  Map<String, dynamic> toJson() => {
    'account': accountKey,
    'items': [for (final entry in _entries.values) entry.toJson()],
  };

  factory BookmarkCollection.fromJson(Map<String, dynamic> json) =>
      BookmarkCollection(
        accountKey: json['account'] as String?,
        entries: [
          for (final item in json['items'] as List)
            Bookmark.fromJson(item as Map<String, dynamic>),
        ],
      );
}
