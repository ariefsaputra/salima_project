import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:salima/features/about/about_screen.dart';

void main() {
  test('versi di Tentang Aplikasi sama dengan pubspec.yaml', () {
    final version = RegExp(
      r'^version: (.+)\+\d+\s*$',
      multiLine: true,
    ).firstMatch(File('pubspec.yaml').readAsStringSync())!.group(1);

    expect(AboutScreen.version, version);
  });
}
