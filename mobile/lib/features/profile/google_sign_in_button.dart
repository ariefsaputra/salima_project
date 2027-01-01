import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import 'account_controller.dart';
import 'signed_in_dialog.dart';

/// Tombol masuk beserta prosesnya. Keberhasilan tampil sebagai pop-up,
/// kegagalan sebagai snackbar.
///
/// Warna dan logonya mengikuti panduan merek Google.
class GoogleSignInButton extends ConsumerWidget {
  const GoogleSignInButton({super.key, this.onSignedIn});

  final VoidCallback? onSignedIn;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final busy = ref.watch(accountControllerProvider);

    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF1F1F1F),
        disabledForegroundColor: const Color(0xFF1F1F1F),
        minimumSize: const Size(double.infinity, 52),
        side: const BorderSide(color: Color(0xFF747775)),
        shape: const StadiumBorder(),
      ),
      onPressed: busy ? null : () => _signIn(context, ref),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          busy
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Image.asset(
                  'assets/images/google_g.png',
                  width: 20,
                  height: 20,
                ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(busy ? 'Menghubungkan…' : 'Masuk dengan Google'),
          ),
        ],
      ),
    );
  }

  Future<void> _signIn(BuildContext context, WidgetRef ref) async {
    // Tombol ini hilang dari Profil begitu login berhasil, jadi pop-up-nya
    // tidak boleh bergantung pada context tombol.
    final navigator = Navigator.of(context, rootNavigator: true);
    String? name;
    final signedIn = await reportAccountAction(context, () async {
      final account = await ref
          .read(accountControllerProvider.notifier)
          .signIn();
      name = account.google!.name;
      return null;
    });
    if (!signedIn) return;

    if (navigator.mounted) {
      await showSignedInDialog(navigator.context, name: name!);
    }
    onSignedIn?.call();
  }
}

/// Menampilkan pesan dari [action], atau alasan kegagalannya. Pesan null berarti
/// pemanggil menampilkan hasilnya sendiri. Bernilai true jika berhasil.
Future<bool> reportAccountAction(
  BuildContext context,
  Future<String?> Function() action,
) async {
  final messenger = ScaffoldMessenger.of(context);
  var succeeded = false;
  String? message;
  try {
    message = await action();
    succeeded = true;
  } on ApiException catch (error) {
    message = error.message;
  } catch (error) {
    debugPrint('Akun: $error');
    message = 'Terjadi kesalahan. Coba lagi.';
  }
  messenger.hideCurrentSnackBar();
  if (message != null) {
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }
  return succeeded;
}
