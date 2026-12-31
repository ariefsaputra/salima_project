import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

final introStoreProvider = Provider<IntroStore>((ref) => IntroStore());

/// Tanda bahwa layar perkenalan sudah selesai dilihat di HP ini.
///
/// Disimpan sebagai berkas sendiri, bukan di SharedPreferences, karena isi
/// SharedPreferences dipulihkan Android dari cadangan. Berkas ini dikecualikan
/// di `backup_rules.xml` dan `data_extraction_rules.xml`, jadi perkenalan
/// tampil lagi setelah aplikasi dipasang ulang.
class IntroStore {
  IntroStore({Future<Directory> Function()? root})
    : _root = root ?? getApplicationSupportDirectory;

  final Future<Directory> Function() _root;

  Future<File> _file() async => File('${(await _root()).path}/intro_done');

  /// Jika penyimpanan bermasalah, perkenalan dilewati supaya tidak muncul
  /// setiap aplikasi dibuka.
  Future<bool> isDone() async {
    try {
      return await (await _file()).exists();
    } catch (error) {
      debugPrint('Tanda perkenalan tidak terbaca: $error');
      return true;
    }
  }

  Future<void> markDone() async {
    try {
      await (await _file()).create(recursive: true);
    } catch (error) {
      debugPrint('Tanda perkenalan gagal disimpan: $error');
    }
  }
}
