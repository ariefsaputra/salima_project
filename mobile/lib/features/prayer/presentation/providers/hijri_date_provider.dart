import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../hijri/hijri_calendar.dart';

/// Tanggal hijriah hari ini, contoh "20 Rajab 1448 H", sama dengan yang di
/// layar Kalender Hijriah. Null jika di luar rentang datanya; layar lalu cukup
/// menampilkan tanggal masehi.
final hijriDateProvider = FutureProvider<String?>((ref) async {
  final calendar = await ref.watch(hijriCalendarProvider.future);
  return calendar.label(DateTime.now());
});
