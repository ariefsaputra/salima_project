import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/date_labels.dart';
import '../../../../core/theme/app_colors.dart';

/// Halaman yang dibaca per hari selama tujuh hari, dengan garis target.
class WeekChart extends StatelessWidget {
  const WeekChart({super.key, required this.week, required this.target});

  final List<({DateTime date, int count})> week;
  final int? target;

  static const _barArea = 84.0;
  static const _valueHeight = 18.0;
  static const _days = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Ahd'];

  @override
  Widget build(BuildContext context) {
    final top = [
      1,
      ?target,
      for (final day in week) day.count,
    ].reduce(math.max);
    double height(int count) => _barArea * count / top;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.2,
          child: Column(
            children: [
              SizedBox(
                height: _barArea + _valueHeight,
                child: Stack(
                  children: [
                    if (target case final target?)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: height(target) - 0.75,
                        child: const _DashedLine(),
                      ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (final day in week)
                          Expanded(
                            child: Semantics(
                              label:
                                  '${dayName(day.date)}, ${day.count} halaman',
                              excludeSemantics: true,
                              child: _Bar(day.count, height(day.count)),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              ExcludeSemantics(
                child: Row(
                  children: [
                    for (final (index, day) in week.indexed)
                      Expanded(
                        child: Text(
                          index == week.length - 1
                              ? 'Hari ini'
                              : _days[day.date.weekday - 1],
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.visible,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: index == week.length - 1
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: index == week.length - 1
                                ? AppColors.forestGreen
                                : AppColors.textSecondary,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (target case final target?) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              const SizedBox(width: 18, child: _DashedLine()),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Target $target halaman sehari',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar(this.count, this.height);

  final int count;
  final double height;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.end,
    children: [
      Container(
        height: WeekChart._valueHeight,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 3),
        // Menutup garis target di belakang angkanya.
        color: AppColors.surface,
        child: Text(
          '$count',
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            height: 1,
            color: AppColors.textPrimary,
          ),
        ),
      ),
      Container(
        width: 20,
        height: count == 0 ? 2 : math.max(height, 4),
        decoration: BoxDecoration(
          color: count == 0 ? const Color(0xFFC9D3CC) : AppColors.success,
          borderRadius: count == 0
              ? null
              : const BorderRadius.vertical(top: Radius.circular(4)),
        ),
      ),
    ],
  );
}

class _DashedLine extends StatelessWidget {
  const _DashedLine();

  @override
  Widget build(BuildContext context) =>
      const CustomPaint(size: Size(double.infinity, 1.5), painter: _Dashes());
}

class _Dashes extends CustomPainter {
  const _Dashes();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.warning
      ..strokeWidth = 1.5;
    for (var x = 0.0; x < size.width; x += 6) {
      canvas.drawLine(
        Offset(x, size.height / 2),
        Offset(math.min(x + 3.5, size.width), size.height / 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => false;
}
