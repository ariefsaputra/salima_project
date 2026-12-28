import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/prayer_schedule.dart';

const String prayerApiUrl =
    'https://api.myquran.com/v3/sholat/jadwal/'
    'eda80a3d5b344bc40f3bc04f65b7a357/today'
    '?tz=Asia%2FJakarta';

final dioProvider = Provider<Dio>((ref) {
  return Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
      headers: {
        'Accept': 'application/json',
      },
    ),
  );
});

final todayPrayerScheduleProvider =
FutureProvider<PrayerSchedule>((ref) async {
  final dio = ref.watch(dioProvider);

  try {
    final response = await dio.get(prayerApiUrl);

    final Map<String, dynamic> json;

    if (response.data is String) {
      json = Map<String, dynamic>.from(
        jsonDecode(response.data) as Map,
      );
    } else {
      json = Map<String, dynamic>.from(response.data as Map);
    }

    return PrayerSchedule.fromJson(json);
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