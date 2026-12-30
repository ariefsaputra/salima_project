import 'package:flutter/material.dart';

/// Kartu yang mengecil sedikit saat ditekan.
class PressableCard extends StatefulWidget {
  const PressableCard({
    super.key,
    required this.child,
    this.onTap,
    this.color,
    this.gradient,
    this.pressedScale = 0.97,
  });

  final Widget child;
  final VoidCallback? onTap;
  final Color? color;

  /// Latar kartu. Riak sentuhan tetap tampil di atasnya.
  final Gradient? gradient;
  final double pressedScale;

  @override
  State<PressableCard> createState() => _PressableCardState();
}

class _PressableCardState extends State<PressableCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final content = InkWell(
      onTap: widget.onTap,
      onHighlightChanged: (pressed) => setState(() => _pressed = pressed),
      child: widget.child,
    );

    return AnimatedScale(
      scale: _pressed ? widget.pressedScale : 1,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOut,
      child: Card(
        color: widget.color,
        clipBehavior: Clip.antiAlias,
        child: widget.gradient == null
            ? content
            : Ink(
                decoration: BoxDecoration(gradient: widget.gradient),
                child: content,
              ),
      ),
    );
  }
}
