import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/segmented_pill.dart';
import 'khatam_tab.dart';
import 'quran_progress_provider.dart';
import 'tahfidz_tab.dart';

/// Progress Mengaji: bacaan sampai khatam, dan hafalan.
class ProgressScreen extends ConsumerStatefulWidget {
  const ProgressScreen({super.key});

  @override
  ConsumerState<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends ConsumerState<ProgressScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(quranProgressProvider).value;

    return Scaffold(
      appBar: AppBar(title: const Text('Progress Mengaji')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: SegmentedPill(
                labels: const ['Khatam', 'Tahfidz'],
                selected: _tab,
                onSelected: (tab) => setState(() => _tab = tab),
              ),
            ),
            Expanded(
              child: progress == null
                  ? const Center(child: CircularProgressIndicator())
                  : _tab == 0
                  ? KhatamTab(progress: progress)
                  : TahfidzTab(progress: progress),
            ),
          ],
        ),
      ),
    );
  }
}
