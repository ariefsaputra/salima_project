import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../quran/data/models/tafsir.dart';

/// Satu bagian tafsir. Arah dan font mengikuti huruf terbanyak di bagian itu,
/// karena tafsir berbahasa Inggris juga memuat kutipan Arab.
class TafsirBlockView extends StatelessWidget {
  const TafsirBlockView(this.block, {super.key, this.text});

  final TafsirBlock block;

  /// Pengganti teks lengkapnya, untuk cuplikan.
  final String? text;

  static final _arabicLetter = RegExp(r'\p{Script=Arabic}', unicode: true);
  static final _latinLetter = RegExp(r'\p{Script=Latin}', unicode: true);

  static bool isMostlyArabic(String text) {
    // Awal teks sudah cukup, dan bagian terpanjang puluhan ribu huruf.
    final sample = text.length > 400 ? text.substring(0, 400) : text;
    return _arabicLetter.allMatches(sample).length >
        _latinLetter.allMatches(sample).length;
  }

  @override
  Widget build(BuildContext context) {
    final content = text ?? block.text;
    final isArabic = isMostlyArabic(content);
    final direction = isArabic ? TextDirection.rtl : TextDirection.ltr;
    final isHeading = block.type == TafsirBlockType.heading;
    final colors = Theme.of(context).colorScheme;

    final style = TextStyle(
      fontFamily: isArabic
          ? AppTypography.arabicFont
          : isHeading
          ? AppTypography.headingFont
          : AppTypography.bodyFont,
      fontFamilyFallback: const [AppTypography.arabicFont],
      fontSize: (isArabic ? 19.0 : 15.0) + (isHeading ? 2 : 0),
      height: isArabic ? 1.9 : 1.65,
      fontWeight: isHeading ? FontWeight.w700 : FontWeight.w400,
      color: isHeading ? colors.primary : colors.onSurface,
    );
    final body = Text(content, textDirection: direction, style: style);

    return Directionality(
      textDirection: direction,
      child: switch (block.type) {
        TafsirBlockType.heading || TafsirBlockType.paragraph => SizedBox(
          width: double.infinity,
          child: body,
        ),
        TafsirBlockType.quote => Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.cream,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(AppIcons.quotes, color: AppColors.warning, size: 22),
              const SizedBox(width: 12),
              Expanded(child: body),
            ],
          ),
        ),
        TafsirBlockType.listItem => Padding(
          padding: EdgeInsetsDirectional.only(start: 16.0 * block.depth),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(block.marker, style: style),
              const SizedBox(width: 8),
              Expanded(child: body),
            ],
          ),
        ),
      },
    );
  }
}

/// Awal tafsir. Teks panjang dipotong di antara kata dan memudar di bawahnya,
/// supaya jelas masih ada lanjutannya.
class TafsirPreview extends StatelessWidget {
  const TafsirPreview(this.tafsir, {super.key});

  final Tafsir tafsir;

  static const _limit = 450;

  static (List<(TafsirBlock, String)>, bool isCut) cut(
    List<TafsirBlock> blocks,
  ) {
    final parts = <(TafsirBlock, String)>[];
    var room = _limit;

    for (final block in blocks) {
      if (block.text.length <= room) {
        parts.add((block, block.text));
        room -= block.text.length;
        continue;
      }

      final end = block.text.lastIndexOf(RegExp(r'\s'), room);
      if (end > 0) parts.add((block, block.text.substring(0, end)));
      return (parts, true);
    }
    return (parts, false);
  }

  @override
  Widget build(BuildContext context) {
    final (parts, isCut) = cut(tafsir.blocks);
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, (block, text)) in parts.indexed) ...[
          if (index > 0) const SizedBox(height: 10),
          TafsirBlockView(block, text: text),
        ],
      ],
    );
    if (!isCut) return content;

    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (rect) => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.white, Colors.white, Colors.transparent],
        stops: [0, 0.6, 1],
      ).createShader(rect),
      child: content,
    );
  }
}
