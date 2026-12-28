import 'package:flutter/material.dart';

class QcfWord {
  final String codeV2;
  final String unicodeText;
  final String charType;
  final int position;
  final int lineNumber;
  final String verseKey;

  const QcfWord({
    required this.codeV2,
    required this.unicodeText,
    required this.charType,
    required this.position,
    required this.lineNumber,
    required this.verseKey,
  });

  factory QcfWord.fromJson(
      Map<String, dynamic> json, {
        required String verseKey,
      }) {
    return QcfWord(
      codeV2: json['code_v2'] ?? '',
      unicodeText: json['text_qpc_hafs'] ?? '',
      charType: json['char_type_name'] ?? 'word',
      position: json['position'] ?? 0,
      lineNumber: json['line_number'] ?? 0,
      verseKey: verseKey,
    );
  }
}

class QcfMushafLine extends StatelessWidget {
  final List<QcfWord> words;
  final double fontSize;

  const QcfMushafLine({
    super.key,
    required this.words,
    this.fontSize = 28,
  });

  @override
  Widget build(BuildContext context) {
    final sortedWords = [...words]
      ..sort((a, b) => a.position.compareTo(b.position));

    return SizedBox(
      width: double.infinity,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: RichText(
          textAlign: TextAlign.center,
          text: TextSpan(
            children: [
              for (int i = 0; i < sortedWords.length; i++) ...[
                if (i > 0)
                  const TextSpan(text: ' '),

                TextSpan(
                  text: sortedWords[i].charType == 'end'
                      ? sortedWords[i].unicodeText
                      : sortedWords[i].codeV2,
                  style: TextStyle(
                    fontFamily: sortedWords[i].charType == 'end'
                        ? 'UthmanicHafs'
                        : 'QcfPage1',
                    fontSize: fontSize,
                    height: 2.0,
                    color: const Color(0xFF24352E),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}