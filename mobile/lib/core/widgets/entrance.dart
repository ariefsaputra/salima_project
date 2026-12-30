import 'package:flutter/material.dart';

/// Muncul sambil naik sedikit, mengikuti [animation] yang dipakai bersama
/// supaya bagian-bagian layar masuk berurutan.
class Entrance extends StatelessWidget {
  const Entrance({
    super.key,
    required this.animation,
    required this.start,
    this.rise = 28,
    required this.child,
  });

  /// Lama satu bagian masuk, terhadap lama seluruh [animation].
  static const _span = 0.45;

  final Animation<double> animation;

  /// Saat bagian ini mulai masuk, dari 0 sampai 0.55.
  final double start;

  /// Jarak naiknya, dalam piksel logis.
  final double rise;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final interval = Interval(start, start + _span, curve: Curves.easeOutCubic);

    return FadeTransition(
      opacity: animation.drive(CurveTween(curve: interval)),
      child: AnimatedBuilder(
        animation: animation,
        builder: (_, child) => Transform.translate(
          offset: Offset(0, rise * (1 - interval.transform(animation.value))),
          child: child,
        ),
        child: child,
      ),
    );
  }
}
