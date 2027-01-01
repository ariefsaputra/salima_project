import 'package:flutter/material.dart';

import '../../data/models/verse_search.dart';
import '../../data/search_matcher.dart';
import 'bookmark_button.dart';
import 'highlighted_text.dart';
import 'mushaf_page_view.dart';
import 'translation_remark.dart';

/// Satu ayat dari hasil pencarian.
class FoundVerseCard extends StatelessWidget {
  const FoundVerseCard({
    super.key,
    required this.verse,
    required this.surahName,
    required this.matcher,
    required this.onTap,
    this.translationOnly = false,
  });

  final FoundVerse verse;
  final String surahName;

  /// Null jika tidak ada kata yang perlu disorot.
  final SearchMatcher? matcher;
  final VoidCallback onTap;

  /// Terjemahan utuh tanpa teks Arab, bukan potongan keduanya.
  final bool translationOnly;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    Widget highlighted(
      String text,
      TextStyle style, {
      required int lead,
      int? maxLines,
      TextDirection direction = TextDirection.ltr,
    }) {
      final shown = maxLines == null
          ? text
          : matcher?.excerpt(text, lead: lead) ?? text;
      return HighlightedText(
        shown,
        ranges: matcher?.matches(shown) ?? const [],
        style: style,
        textDirection: direction,
        maxLines: maxLines,
      );
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 6, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '$surahName · Ayat ${verse.ayahNumber}',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontSize: 15,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                  BookmarkButton(
                    surahNumber: verse.surahNumber,
                    ayahNumber: verse.ayahNumber,
                    pageNumber: verse.pageNumber,
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!translationOnly)
                      highlighted(
                        verse.text,
                        TextStyle(
                          fontFamily: MushafFont.uthmani,
                          fontSize: 23,
                          height: 1.8,
                          color: theme.colorScheme.onSurface,
                        ),
                        lead: 24,
                        maxLines: 2,
                        direction: TextDirection.rtl,
                      ),
                    if (verse.translation.isNotEmpty) ...[
                      if (!translationOnly) const SizedBox(height: 6),
                      highlighted(
                        verse.translation,
                        theme.textTheme.bodyMedium!,
                        lead: 40,
                        maxLines: translationOnly ? null : 3,
                      ),
                      TranslationRemark(verse.remark),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
