import 'package:flutter/material.dart';

/// Sumber atau catatan khusus satu ayat, di bawah terjemahannya. Kosong untuk
/// ayat biasa.
class TranslationRemark extends StatelessWidget {
  const TranslationRemark(this.remark, {super.key});

  final String? remark;

  @override
  Widget build(BuildContext context) {
    final remark = this.remark;
    if (remark == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(remark, style: Theme.of(context).textTheme.bodySmall),
    );
  }
}
