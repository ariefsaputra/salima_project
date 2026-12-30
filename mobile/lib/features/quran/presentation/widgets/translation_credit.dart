import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/translation_provider.dart';

/// Sumber terjemahan yang sedang tampil.
class TranslationCredit extends ConsumerWidget {
  const TranslationCredit({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final translation = ref.watch(selectedTranslationProvider).value;

    return Text(
      translation == null ? '' : 'Terjemahan: ${translation.label}',
      style: Theme.of(context).textTheme.bodySmall,
    );
  }
}
