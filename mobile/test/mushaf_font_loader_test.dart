import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salima/features/quran/data/repositories/mushaf_font_loader.dart';

class _FontServer implements HttpClientAdapter {
  _FontServer(this.bytes);

  Uint8List bytes;
  int downloads = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    downloads++;
    return ResponseBody.fromBytes(bytes, 200);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const url = 'https://cdn.test/p2.ttf';
  final font = File('assets/fonts/quran/qcf_v2/p1.ttf').readAsBytesSync();
  late Directory root;
  late _FontServer server;

  MushafFontLoader loader() => MushafFontLoader(
    dio: Dio()..httpClientAdapter = server,
    root: () async => root,
  );

  setUp(() {
    root = Directory.systemTemp.createTempSync('fonts');
    server = _FontServer(font);
  });

  tearDown(() => root.deleteSync(recursive: true));

  test('font diunduh sekali lalu dibaca dari perangkat', () async {
    expect(await loader().load(2, url), 'QcfPage2');
    expect(await loader().load(2, url), 'QcfPage2');
    expect(server.downloads, 1);
  });

  test('font terpotong ditolak dan dicoba lagi', () async {
    server.bytes = Uint8List.sublistView(font, 0, font.length ~/ 2);
    final fonts = loader();
    expect(await fonts.load(2, url), isNull);

    server.bytes = font;
    expect(await fonts.load(2, url), 'QcfPage2');
  });

  test('font tersimpan yang rusak diunduh ulang', () async {
    await loader().load(2, url);
    root
        .listSync(recursive: true)
        .whereType<File>()
        .single
        .writeAsStringSync('rusak');

    expect(await loader().load(2, url), 'QcfPage2');
    expect(server.downloads, 2);
  });

  test('tanpa URL tidak ada unduhan', () async {
    expect(await loader().load(2, null), isNull);
    expect(await loader().load(1, null), 'QcfPage1');
    expect(server.downloads, 0);
  });
}
