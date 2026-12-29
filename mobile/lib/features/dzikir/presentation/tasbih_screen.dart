import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/segmented_pill.dart';
import 'dzikir_provider.dart';

class TasbihScreen extends ConsumerWidget {
  const TasbihScreen({super.key});

  static const _targets = [33, 100, 0];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final tasbih = ref.watch(tasbihProvider).value;
    final notifier = ref.read(tasbihProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tasbih Digital'),
        actions: [
          IconButton(
            tooltip: 'Ulangi dari nol',
            icon: const Icon(AppIcons.arrowCounterClockwise),
            onPressed: tasbih == null || tasbih.count == 0
                ? null
                : notifier.reset,
          ),
        ],
      ),
      body: tasbih == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                SegmentedPill(
                  labels: const ['33', '100', 'Tanpa batas'],
                  selected: _targets.indexOf(tasbih.target),
                  onSelected: (index) {
                    if (_targets[index] != tasbih.target) {
                      notifier.setTarget(_targets[index]);
                    }
                  },
                ),
                const SizedBox(height: 40),
                Center(
                  child: _TapCircle(
                    tasbih: tasbih,
                    onTap: () {
                      // Getaran lebih kuat menandai putaran yang penuh.
                      (tasbih.target != 0 &&
                              (tasbih.count + 1) % tasbih.target == 0)
                          ? HapticFeedback.heavyImpact()
                          : HapticFeedback.lightImpact();
                      notifier.add();
                    },
                  ),
                ),
                const SizedBox(height: 32),
                Text(
                  tasbih.target == 0
                      ? 'Ketuk lingkaran untuk menghitung'
                      : '${tasbih.rounds} putaran selesai · '
                            'total ${tasbih.count}',
                  textAlign: TextAlign.center,
                  style: text.bodyMedium,
                ),
              ],
            ),
    );
  }
}

class _TapCircle extends StatelessWidget {
  const _TapCircle({required this.tasbih, required this.onTap});

  final Tasbih tasbih;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final target = tasbih.target;

    return Semantics(
      button: true,
      label: 'Hitung',
      value: '${tasbih.inRound}',
      excludeSemantics: true,
      onTap: onTap,
      child: SizedBox.square(
        dimension: 260,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CircularProgressIndicator(
              value: target == 0 ? 0 : tasbih.inRound / target,
              strokeWidth: 10,
              strokeCap: StrokeCap.round,
              color: AppColors.forestGreen,
              backgroundColor: AppColors.sage.withValues(alpha: 0.3),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Material(
                color: tasbih.roundComplete
                    ? AppColors.forestGreen
                    : AppColors.surface,
                shape: const CircleBorder(),
                elevation: 3,
                shadowColor: AppColors.forestGreen.withValues(alpha: 0.3),
                clipBehavior: Clip.antiAlias,
                child: InkWell(onTap: onTap, child: _Count(tasbih)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count(this.tasbih);

  final Tasbih tasbih;

  @override
  Widget build(BuildContext context) {
    final color = tasbih.roundComplete ? Colors.white : AppColors.forestGreen;

    return Padding(
      padding: const EdgeInsets.all(32),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${tasbih.inRound}',
              style: TextStyle(
                fontFamily: AppTypography.headingFont,
                fontSize: 72,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
            if (tasbih.target != 0)
              Text(
                'dari ${tasbih.target}',
                style: TextStyle(fontSize: 14, color: color),
              ),
          ],
        ),
      ),
    );
  }
}
