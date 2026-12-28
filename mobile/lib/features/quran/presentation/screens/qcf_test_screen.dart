import 'package:flutter/material.dart';
import '../widgets/qcf_mushaf_line.dart';

class QcfTestScreen extends StatelessWidget {
  const QcfTestScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final words = [
      const QcfWord(
        codeV2: 'ﱁ',
        unicodeText: 'بِسۡمِ',
        charType: 'word',
        position: 1,
        lineNumber: 2,
        verseKey: '1:1',
      ),
      const QcfWord(
        codeV2: 'ﱂ',
        unicodeText: 'ٱللَّهِ',
        charType: 'word',
        position: 2,
        lineNumber: 2,
        verseKey: '1:1',
      ),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF7F5EE),
      appBar: AppBar(
        title: const Text('QCF V2 Font Test'),
        backgroundColor: const Color(0xFF174E40),
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const SizedBox(height: 30),
            const Text(
              'Pengujian Mushaf Salima',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 40),
            QcfMushafLine(
              words: words,
              fontSize: 36,
            ),
            const SizedBox(height: 30),
            const Text(
              'Jika glyph tampil dengan benar, '
                  'font QCF V2 berhasil dimuat.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}