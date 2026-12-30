import 'package:flutter/material.dart';

/// Memudarkan kartu "memuat" menjadi isinya.
class LoadedFade extends StatelessWidget {
  const LoadedFade({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 350),
    // Tinggi keduanya bisa berbeda; tepi atasnya tetap sejajar.
    layoutBuilder: (current, previous) => Stack(
      alignment: Alignment.topCenter,
      children: [...previous, ?current],
    ),
    // Tanpa key, AnimatedSwitcher langsung membuang kartu lama dan tempatnya
    // kosong sesaat.
    child: KeyedSubtree(key: ValueKey(child.runtimeType), child: child),
  );
}
