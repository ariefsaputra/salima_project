import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'prayer_provider.dart';

/// Tanggal hijriah hari ini, contoh "20 Rajab 1448 H". Null jika tidak dapat
/// dimuat; layar lalu cukup menampilkan tanggal masehi.
///
/// Hasil hitungan kalender Ummul Qura, jadi bisa berbeda sehari dari ketetapan
/// Kementerian Agama.
final hijriDateProvider = FutureProvider<String?>((ref) async {
  final now = DateTime.now();
  final date = [
    now.year,
    now.month.toString().padLeft(2, '0'),
    now.day.toString().padLeft(2, '0'),
  ].join('-');

  try {
    final response = await ref
        .watch(dioProvider)
        .get<Map<String, dynamic>>(
          'https://api.myquran.com/v3/cal/hijr/$date',
          queryParameters: {'method': 'islamic-umalqura'},
        );
    return parseHijriDate(response.data);
  } catch (_) {
    return null;
  }
});

String? parseHijriDate(Map<String, dynamic>? json) => switch (json) {
  {
    'status': true,
    'data': {
      'hijr': {
        'day': final int day,
        'monthName': final String month,
        'year': final int year,
      },
    },
  } =>
    '$day $month $year H',
  _ => null,
};
