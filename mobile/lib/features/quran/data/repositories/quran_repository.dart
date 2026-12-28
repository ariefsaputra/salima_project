
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../models/surah.dart';

class QuranRepository {
  final Dio dio;

  QuranRepository(this.dio);

  /// Mengambil seluruh daftar surah dari MyQuran API V3.
  /// Endpoint: GET /quran
  Future<List<Surah>> getSurahs() async {
    try {
      final response = await dio.get('/quran');

      if (response.data is! Map) {
        throw const FormatException(
          'Format respons API tidak valid.',
        );
      }

      final json = Map<String, dynamic>.from(
        response.data as Map,
      );

      if (json['status'] != true) {
        throw Exception(
          json['message']?.toString() ??
              'Gagal mengambil daftar surah.',
        );
      }

      if (json['data'] is! List) {
        throw const FormatException(
          'Data daftar surah tidak ditemukan.',
        );
      }

      final data = json['data'] as List;

      if (data.isNotEmpty) {
        debugPrint('========== RAW SURAH API ==========');
        debugPrint(data.first.toString());
        debugPrint('===================================');
      }

      final surahs = data.map((item) {
        if (item is! Map) {
          throw const FormatException(
            'Format item surah tidak valid.',
          );
        }

        return Surah.fromJson(
          Map<String, dynamic>.from(item),
        );
      }).toList();

      if (surahs.isEmpty) {
        throw Exception('Daftar surah kosong.');
      }

      debugPrint('========== MYQURAN API ==========');
      debugPrint('Total surah : ${surahs.length}');
      debugPrint('Nama Arab   : ${surahs.first.name}');
      debugPrint('Nama Latin  : ${surahs.first.nameLatin}');
      debugPrint('=================================');

      return surahs;
    } on DioException catch (error) {
      debugPrint('Dio Error: ${error.message}');
      debugPrint('Response: ${error.response?.data}');

      throw Exception(
        error.response?.data is Map
            ? (error.response?.data['message']?.toString() ??
            'Server MyQuran tidak dapat diakses.')
            : (error.message ??
            'Tidak dapat terhubung ke server MyQuran.'),
      );
    } on FormatException catch (error) {
      throw Exception(
        'Format data MyQuran tidak sesuai: ${error.message}',
      );
    }
  }

  /// Pengujian endpoint detail surah.
  /// Endpoint: GET /quran/1
  Future<void> testSurahDetail() async {
    try {
      final response = await dio.get('/quran/1');

      if (response.data is! Map) {
        throw const FormatException(
          'Format respons detail surah tidak valid.',
        );
      }

      final json = Map<String, dynamic>.from(
        response.data as Map,
      );

      debugPrint('======= DETAIL SURAH API =======');
      debugPrint('Status     : ${json['status']}');

      if (json['data'] is Map) {
        final data = Map<String, dynamic>.from(
          json['data'] as Map,
        );

        debugPrint('Name       : ${data['name']}');
        debugPrint('Name Latin : ${data['name_latin']}');
        debugPrint('================================');
      } else {
        debugPrint('Data detail tidak ditemukan.');
      }
    } catch (error) {
      debugPrint('Gagal test detail surah: $error');
      rethrow;
    }
  }
}
