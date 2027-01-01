import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../dzikir/data/dzikir.dart';

final hijriCalendarProvider = FutureProvider<HijriCalendar>((ref) async {
  final json = await rootBundle.loadString('assets/data/hijri_calendar.json');
  return HijriCalendar.fromJson(jsonDecode(json) as Map<String, dynamic>);
});

/// Kalender hijriah menurut kriteria Kementerian Agama, untuk rentang tahun
/// yang ada di datanya. Dibuat oleh `tool/build_hijri_calendar.py`.
class HijriCalendar {
  const HijriCalendar({required this.months, required this.events});

  final List<HijriMonth> months;
  final List<HijriEvent> events;

  factory HijriCalendar.fromJson(Map<String, dynamic> json) {
    final firstYear = json['first_year'] as int;
    final starts = [
      for (final day in json['month_starts'] as List)
        DateTime.parse('${day}T00:00:00Z'),
    ];
    final hadiths = (json['hadiths'] as Map<String, dynamic>).map(
      (id, value) =>
          MapEntry(id, Hadith.fromJson(id, value as Map<String, dynamic>)),
    );

    return HijriCalendar(
      months: [
        for (var index = 0; index < starts.length - 1; index++)
          HijriMonth(
            year: firstYear + index ~/ 12,
            month: index % 12 + 1,
            start: starts[index],
            length: starts[index + 1].difference(starts[index]).inDays,
          ),
      ],
      events: [
        for (final event
            in (json['events'] as List).cast<Map<String, dynamic>>())
          HijriEvent.fromJson(event, hadiths),
      ],
    );
  }

  /// Letak bulan yang memuat [date] di [months]. Null di luar rentang data.
  int? indexOf(DateTime date) {
    final index = months.indexWhere((month) => month.dayOf(date) != null);
    return index < 0 ? null : index;
  }

  /// Contoh: "20 Rajab 1448 H". Null di luar rentang data.
  String? label(DateTime date) {
    final index = indexOf(date);
    if (index == null) return null;
    final month = months[index];
    return '${month.dayOf(date)} ${month.label}';
  }

  /// Yang bertanggal lebih dulu, lalu yang pekanan, lalu yang harinya bebas.
  List<HijriEvent> eventsIn(HijriMonth month) {
    int order(HijriEvent event) =>
        event.days.firstOrNull ?? (event.weekdays.isEmpty ? 32 : 31);
    return [
      for (final event in events)
        if (event.appliesTo(month.month)) event,
    ]..sort((a, b) => order(a).compareTo(order(b)));
  }

  /// Hari raya dan hari yang dilarang berpuasa meniadakan puasa sunnah.
  List<HijriEvent> eventsOn(HijriMonth month, int day) {
    final weekday = month.dateOf(day).weekday;
    final found = [
      for (final event in eventsIn(month))
        if (event.days.contains(day) || event.weekdays.contains(weekday)) event,
    ];
    final forbidden = [
      for (final event in found)
        if (event.forbidsFasting) event,
    ];
    return forbidden.isEmpty ? found : forbidden;
  }

  /// Tanggal [event] yang benar-benar berlaku di [month].
  List<int> daysOf(HijriEvent event, HijriMonth month) => [
    for (var day = 1; day <= month.length; day++)
      if (eventsOn(month, day).contains(event)) day,
  ];
}

class HijriMonth {
  const HijriMonth({
    required this.year,
    required this.month,
    required this.start,
    required this.length,
  });

  static const _names = [
    'Muharam',
    'Safar',
    'Rabiulawal',
    'Rabiulakhir',
    'Jumadilawal',
    'Jumadilakhir',
    'Rajab',
    'Syakban',
    'Ramadan',
    'Syawal',
    'Zulkaidah',
    'Zulhijah',
  ];

  final int year;
  final int month;

  /// Tanggal masehi dari tanggal 1, dalam UTC agar hitungan harinya tetap.
  final DateTime start;
  final int length;

  /// Contoh: "Rajab 1448 H".
  String get label => '${_names[month - 1]} $year H';

  /// Awal bulan-bulan ini ditetapkan pemerintah lewat sidang isbat.
  bool get decidedByIsbat => const [9, 10, 12].contains(month);

  DateTime dateOf(int day) => start.add(Duration(days: day - 1));

  /// Null jika [date] bukan di bulan ini.
  int? dayOf(DateTime date) {
    final day =
        DateTime.utc(date.year, date.month, date.day).difference(start).inDays +
        1;
    return day >= 1 && day <= length ? day : null;
  }
}

enum HijriEventKind {
  /// Dua hari raya.
  raya,
  sunnah,
  wajib,

  /// Hari yang dilarang untuk berpuasa, selain hari raya.
  dilarang,
}

class HijriEvent {
  const HijriEvent({
    required this.title,
    required this.kind,
    required this.note,
    required this.hadiths,
    this.month,
    this.except = const [],
    this.days = const [],
    this.weekdays = const [],
    this.when,
  });

  final String title;
  final HijriEventKind kind;
  final String note;
  final List<Hadith> hadiths;

  /// Null untuk setiap bulan, selain yang ada di [except].
  final int? month;
  final List<int> except;

  /// Tanggal yang ditandai. Kosong jika harinya tidak tertentu.
  final List<int> days;

  /// Hari dalam sepekan, 1 untuk Senin.
  final List<int> weekdays;

  /// Keterangan waktu jika [days] kosong.
  final String? when;

  factory HijriEvent.fromJson(
    Map<String, dynamic> json,
    Map<String, Hadith> hadiths,
  ) => HijriEvent(
    title: json['title'] as String,
    kind: HijriEventKind.values.byName(json['kind'] as String),
    note: json['note'] as String,
    hadiths: [for (final id in json['hadiths'] as List) hadiths[id]!],
    month: json['month'] as int?,
    except: (json['except'] as List? ?? const []).cast<int>(),
    days: (json['days'] as List? ?? const []).cast<int>(),
    weekdays: (json['weekdays'] as List? ?? const []).cast<int>(),
    when: json['when'] as String?,
  );

  /// Ditandai di kalender, jadi catatannya bernomor.
  bool get isMarked => days.isNotEmpty || weekdays.isNotEmpty;

  bool get forbidsFasting =>
      kind == HijriEventKind.raya || kind == HijriEventKind.dilarang;

  bool appliesTo(int month) =>
      (this.month == null || this.month == month) && !except.contains(month);
}
