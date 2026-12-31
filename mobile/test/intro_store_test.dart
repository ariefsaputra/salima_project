import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:salima/features/intro/intro_store.dart';

void main() {
  test('tanda perkenalan bertahan dan tidak ikut dicadangkan', () async {
    final root = Directory.systemTemp.createTempSync('salima');
    addTearDown(() => root.deleteSync(recursive: true));
    IntroStore open() =>
        IntroStore(root: () async => Directory('${root.path}/files'));

    expect(await open().isDone(), isFalse);
    await open().markDone();
    expect(await open().isDone(), isTrue);

    // Nama berkasnya harus sama dengan pengecualian cadangan Android.
    final name = root.listSync(recursive: true).whereType<File>().single.uri;
    for (final (rules, times) in const [
      ('backup_rules', 1),
      ('data_extraction_rules', 2),
    ]) {
      final xml = File('android/app/src/main/res/xml/$rules.xml');
      expect(
        'path="${name.pathSegments.last}"'.allMatches(xml.readAsStringSync()),
        hasLength(times),
      );
    }
  });

  test('perkenalan dilewati jika penyimpanan bermasalah', () async {
    final store = IntroStore(
      root: () async => throw const FileSystemException('penuh'),
    );
    expect(await store.isDone(), isTrue);
    await store.markDone();
  });
}
