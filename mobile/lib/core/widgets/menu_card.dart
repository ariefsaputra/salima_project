import 'package:flutter/material.dart';

import '../theme/app_icons.dart';
import 'icon_tile.dart';

/// Kartu menu: ikon, judul, keterangan, dan panah.
///
/// Tanpa [onTap], kartu tampil redup karena fiturnya belum tersedia.
class MenuCard extends StatelessWidget {
  const MenuCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Opacity(
      opacity: onTap == null ? 0.6 : 1,
      child: Card(
        clipBehavior: Clip.antiAlias,
        margin: const EdgeInsets.only(bottom: 10),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 4,
          ),
          leading: IconTile.gold(icon),
          title: Text(title, style: text.titleMedium?.copyWith(fontSize: 15)),
          subtitle: Text(subtitle, style: text.bodySmall),
          trailing: onTap == null
              ? null
              : const Icon(AppIcons.caretRight, size: 20),
          onTap: onTap,
        ),
      ),
    );
  }
}
