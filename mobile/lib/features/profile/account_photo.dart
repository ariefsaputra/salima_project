import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/account/account_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';

/// Foto akun Google dalam lingkaran, atau [fallback] jika tidak ada.
class AccountPhoto extends ConsumerWidget {
  const AccountPhoto({super.key, required this.size, required this.fallback});

  final double size;
  final Widget fallback;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photo = ref.watch(
      accountProvider.select((account) => account.value?.photo),
    );
    if (photo == null) return fallback;

    return ClipOval(
      child: Image.memory(
        photo,
        width: size,
        height: size,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}

/// Foto akun berukuran besar, untuk Profil dan pop-up login.
class AccountAvatar extends StatelessWidget {
  const AccountAvatar({super.key});

  @override
  Widget build(BuildContext context) => const AccountPhoto(
    size: 64,
    fallback: CircleAvatar(
      radius: 32,
      backgroundColor: AppColors.sage,
      child: Icon(AppIcons.userFill, size: 44, color: AppColors.forestGreen),
    ),
  );
}
