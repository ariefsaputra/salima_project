import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/prayer_schedule.dart';
import 'prayer_location_provider.dart';

const _timeZones = {7: 'Asia/Jakarta', 8: 'Asia/Makassar', 9: 'Asia/Jayapura'};

final dioProvider = Provider<Dio>((ref) {
  return Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
      headers: {'Accept': 'application/json'},
    ),
  );
});

final todayPrayerScheduleProvider = FutureProvider<PrayerSchedule>((ref) async {
  final dio = ref.watch(dioProvider);
  // Dimuat ulang hanya saat kotanya berganti.
  final city = await ref.watch(
    prayerLocationProvider.selectAsync((location) => location.city),
  );

  try {
    final response = await dio.get(
      'https://api.myquran.com/v3/sholat/jadwal/${city.id}/today',
      queryParameters: {'tz': _timeZones[city.utcOffset]},
    );

    final Map<String, dynamic> json;

    if (response.data is String) {
      json = Map<String, dynamic>.from(jsonDecode(response.data) as Map);
    } else {
      json = Map<String, dynamic>.from(response.data as Map);
    }

    return PrayerSchedule.fromJson(json, utcOffset: city.utcOffset);
  } on DioException catch (error) {
    throw Exception(
      error.response?.statusMessage ??
          error.message ??
          'Tidak dapat terhubung ke server.',
    );
  } on FormatException catch (error) {
    throw Exception(error.message);
  }
});
