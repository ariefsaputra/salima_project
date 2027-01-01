import 'progress_targets.dart';

/// Jenis tanda, dengan nama yang dipakai backend.
enum MarkKind {
  /// Halaman yang dibaca. Kelompoknya adalah khatam ke berapa, mulai dari 1.
  khatam,

  /// Ayat yang dihafal. Kelompoknya adalah nomor surah.
  tahfidz,

  /// Kapan surah terakhir diulang. Kelompoknya nomor surah, isinya selalu 0.
  murajaah,
}

typedef MarkKey = (MarkKind kind, int group, int item);

/// Tanda yang belum sampai ke server.
typedef MarkChange = ({bool isMarked, String date, DateTime updatedAt});

/// Tanggal per jenis, kelompok, lalu isi.
typedef MarkGroups = Map<MarkKind, Map<int, Map<int, String>>>;

/// Tanggal tanpa jam, misalnya `2027-01-01`. Urutan teksnya sama dengan urutan
/// waktunya.
String dateKey(DateTime date) =>
    '${date.year}-${'${date.month}'.padLeft(2, '0')}-'
    '${'${date.day}'.padLeft(2, '0')}';

/// Seluruh progres mengaji di HP, termasuk yang belum sampai ke server.
class QuranProgress {
  QuranProgress({
    this.accountKey,
    this.syncFailed = false,
    this.latest,
    this.khatamTarget,
    this.tahfidzTarget,
    this._synced = const {},
    this.pending = const {},
  });

  /// Akun tempat progres ini terakhir disinkronkan.
  final String? accountKey;

  /// Tidak disimpan: hanya keterangan untuk layar.
  final bool syncFailed;

  /// Waktu perubahan terbaru yang diketahui.
  final DateTime? latest;

  /// Null jika pengguna belum pernah memilih.
  final KhatamTarget? khatamTarget;
  final TahfidzTarget? tahfidzTarget;

  final MarkGroups _synced;
  final Map<MarkKey, MarkChange> pending;

  /// Tanggal setiap tanda yang berlaku, per jenis dan kelompok.
  late final MarkGroups _marks = _applyPending();

  MarkGroups _applyPending() {
    final marks = {
      for (final MapEntry(key: kind, value: groups) in _synced.entries)
        kind: {
          for (final MapEntry(key: group, value: items) in groups.entries)
            group: {...items},
        },
    };
    for (final MapEntry(key: (kind, group, item), value: change)
        in pending.entries) {
      final items = marks
          .putIfAbsent(kind, () => {})
          .putIfAbsent(group, () => {});
      if (change.isMarked) {
        items[item] = change.date;
      } else {
        items.remove(item);
      }
    }
    return marks;
  }

  /// Tanggal tiap tanda di satu kelompok, misalnya halaman pada khatam ke-1.
  Map<int, String> marksOf(MarkKind kind, int group) =>
      _marks[kind]?[group] ?? const {};

  Map<int, Map<int, String>> groupsOf(MarkKind kind) =>
      _marks[kind] ?? const {};

  bool get isEmpty =>
      khatamTarget == null &&
      tahfidzTarget == null &&
      pending.isEmpty &&
      _synced.values.every((groups) => groups.isEmpty);

  bool get hasPending => pending.isNotEmpty || pendingTargets.isNotEmpty;

  List<ProgressTarget> get pendingTargets => [
    for (final target in <ProgressTarget?>[khatamTarget, tahfidzTarget])
      if (target != null && !target.isSynced) target,
  ];

  /// Waktu untuk perubahan baru. Jam HP bisa dimundurkan, padahal server
  /// memenangkan waktu terbaru.
  DateTime _nextTime(DateTime now) {
    final time = DateTime.fromMillisecondsSinceEpoch(
      now.millisecondsSinceEpoch,
      isUtc: true,
    );
    final latest = this.latest;
    return latest == null || time.isAfter(latest)
        ? time
        : latest.add(const Duration(milliseconds: 1));
  }

  /// Menandai [items], atau membatalkannya. Yang sudah sesuai tidak diubah.
  QuranProgress withMarks(
    MarkKind kind,
    int group,
    Iterable<int> items, {
    required bool isMarked,
    required String date,
    required DateTime now,
  }) {
    final current = marksOf(kind, group);
    final changed = [
      for (final item in items)
        if (current.containsKey(item) != isMarked ||
            // Murajaah mencatat pengulangan terakhir, jadi harinya berpindah.
            (isMarked && kind == MarkKind.murajaah && current[item] != date))
          item,
    ];
    if (changed.isEmpty) return this;

    final updatedAt = _nextTime(now);
    return _copy(
      latest: updatedAt,
      pending: {
        ...pending,
        for (final item in changed)
          (kind, group, item): (
            isMarked: isMarked,
            date: date,
            updatedAt: updatedAt,
          ),
      },
    );
  }

  QuranProgress withKhatamTarget(int? dailyPages, DateTime now) {
    final updatedAt = _nextTime(now);
    return _copy(
      latest: updatedAt,
      khatamTarget: KhatamTarget(dailyPages: dailyPages, updatedAt: updatedAt),
    );
  }

  QuranProgress withTahfidzTarget(
    TahfidzTarget Function(DateTime updatedAt) build,
    DateTime now,
  ) {
    final updatedAt = _nextTime(now);
    return _copy(latest: updatedAt, tahfidzTarget: build(updatedAt));
  }

  QuranProgress withSyncFailed(bool value) => _copy(syncFailed: value);

  /// Untuk akun yang belum mengenal progres ini, semuanya perlu dikirim lagi.
  ///
  /// Kecuali [isMergedByServer]: saat tamu masuk ke akun Google, server sudah
  /// memindahkan datanya, dan nomor khatamnya bisa berubah di sana.
  QuranProgress movedTo(
    String accountKey,
    DateTime now, {
    required bool isMergedByServer,
  }) {
    if (isMergedByServer) return _copy(accountKey: accountKey);

    final updatedAt = _nextTime(now);
    return QuranProgress(
      accountKey: accountKey,
      latest: updatedAt,
      khatamTarget: khatamTarget?.unsynced(),
      tahfidzTarget: tahfidzTarget?.unsynced(),
      pending: {
        for (final MapEntry(key: kind, value: groups) in _marks.entries)
          for (final MapEntry(key: group, value: items) in groups.entries)
            for (final MapEntry(key: item, value: date) in items.entries)
              (kind, group, item): (
                isMarked: true,
                date: date,
                updatedAt: updatedAt,
              ),
      },
    );
  }

  /// Mengganti isi dengan jawaban [server], kecuali perubahan yang dibuat
  /// setelah [sent] dikirim.
  QuranProgress merged({
    required Map<MarkKey, MarkChange> sent,
    required List<ProgressTarget> sentTargets,
    required QuranProgress server,
  }) {
    final latest = [
      ?this.latest,
      ?server.latest,
    ].fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);
    final pending = {
      for (final MapEntry(:key, value: change) in this.pending.entries)
        if (sent[key]?.updatedAt != change.updatedAt) key: change,
    };
    T? pick<T extends ProgressTarget>(T? local, T? remote) =>
        local != null && !local.isSynced && !sentTargets.contains(local)
        ? local
        : remote;

    return QuranProgress(
      accountKey: accountKey,
      // Jam HP yang terlalu maju mengikuti waktu server, asal tidak ada
      // perubahan lain yang masih memakai waktu itu.
      latest: pending.isEmpty && server.latest != null ? server.latest : latest,
      khatamTarget: pick(khatamTarget, server.khatamTarget),
      tahfidzTarget: pick(tahfidzTarget, server.tahfidzTarget),
      synced: server._synced,
      pending: pending,
    );
  }

  QuranProgress _copy({
    String? accountKey,
    bool? syncFailed,
    DateTime? latest,
    KhatamTarget? khatamTarget,
    TahfidzTarget? tahfidzTarget,
    Map<MarkKey, MarkChange>? pending,
  }) => QuranProgress(
    accountKey: accountKey ?? this.accountKey,
    syncFailed: syncFailed ?? this.syncFailed,
    latest: latest ?? this.latest,
    khatamTarget: khatamTarget ?? this.khatamTarget,
    tahfidzTarget: tahfidzTarget ?? this.tahfidzTarget,
    synced: _synced,
    pending: pending ?? this.pending,
  );

  /// Bentuknya sama dengan jawaban server, ditambah yang belum terkirim.
  Map<String, dynamic> toJson() => {
    'account': accountKey,
    for (final kind in MarkKind.values)
      kind.name: [
        for (final MapEntry(key: group, value: items)
            in (_synced[kind] ?? const <int, Map<int, String>>{}).entries)
          {'group': group, 'days': _days(items)},
      ],
    'targets': {
      'khatam': khatamTarget?.toStorage(),
      'tahfidz': tahfidzTarget?.toStorage(),
    },
    'latest_at': latest?.toIso8601String(),
    'pending': [
      for (final MapEntry(:key, :value) in pending.entries)
        changeToJson(key, value),
    ],
  };

  static List<Map<String, dynamic>> _days(Map<int, String> items) {
    final days = <String, List<int>>{};
    for (final MapEntry(key: item, value: date) in items.entries) {
      days.putIfAbsent(date, () => []).add(item);
    }
    return [
      for (final MapEntry(key: date, value: items) in days.entries)
        {'date': date, 'items': items},
    ];
  }

  static Map<String, dynamic> changeToJson(MarkKey key, MarkChange change) => {
    'kind': key.$1.name,
    'group': key.$2,
    'item': key.$3,
    'marked': change.isMarked,
    'date': change.date,
    'updated_at': change.updatedAt.toIso8601String(),
  };

  /// Membaca bentuk dari [toJson] maupun dari server.
  factory QuranProgress.fromJson(Map<String, dynamic> json) {
    DateTime time(Object? value) => DateTime.parse(value as String).toUtc();
    final targets = json['targets'] as Map<String, dynamic>;

    return QuranProgress(
      accountKey: json['account'] as String?,
      latest: json['latest_at'] == null ? null : time(json['latest_at']),
      khatamTarget: switch (targets['khatam']) {
        final Map<String, dynamic> target => KhatamTarget.fromJson(target),
        _ => null,
      },
      tahfidzTarget: switch (targets['tahfidz']) {
        final Map<String, dynamic> target => TahfidzTarget.fromJson(target),
        _ => null,
      },
      synced: {
        for (final kind in MarkKind.values)
          kind: {
            for (final group in json[kind.name] as List)
              (group as Map)['group'] as int: {
                for (final day in group['days'] as List)
                  for (final item in (day as Map)['items'] as List)
                    item as int: day['date'] as String,
              },
          },
      },
      pending: {
        for (final change in json['pending'] as List? ?? const [])
          (
            MarkKind.values.byName((change as Map)['kind'] as String),
            change['group'] as int,
            change['item'] as int,
          ): (
            isMarked: change['marked'] as bool,
            date: change['date'] as String,
            updatedAt: time(change['updated_at']),
          ),
      },
    );
  }
}
