import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import 'account_photo.dart';

/// Pop-up setelah login Google berhasil. Selesai saat ditutup pengguna.
Future<void> showSignedInDialog(BuildContext context, {required String name}) {
  final still = MediaQuery.disableAnimationsOf(context);

  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black54,
    transitionDuration: still
        ? Duration.zero
        : const Duration(milliseconds: 380),
    transitionBuilder: (_, animation, _, child) => FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
      child: ScaleTransition(
        scale: animation.drive(
          Tween(
            begin: 0.8,
            end: 1.0,
          ).chain(CurveTween(curve: Curves.easeOutBack)),
        ),
        child: child,
      ),
    ),
    pageBuilder: (_, _, _) => _SignedInDialog(name: name),
  );
}

class _SignedInDialog extends StatelessWidget {
  const _SignedInDialog({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    icon: const Center(child: _CelebratedAvatar()),
    title: const Text('Login berhasil', textAlign: TextAlign.center),
    content: Text('Masuk sebagai $name.', textAlign: TextAlign.center),
    actions: [
      SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('OK'),
        ),
      ),
    ],
  );
}

/// Foto akun yang membesar, disusul percikan dan tanda centang. Hanya sekali.
class _CelebratedAvatar extends StatefulWidget {
  const _CelebratedAvatar();

  @override
  State<_CelebratedAvatar> createState() => _CelebratedAvatarState();
}

class _CelebratedAvatarState extends State<_CelebratedAvatar>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  late final _photo = _part(0.05, 0.4, Curves.easeOutBack);
  late final _burst = _part(0.25, 0.85, Curves.easeOutCubic);
  late final _badge = _part(0.4, 0.7, Curves.easeOutBack);
  late final _check = _part(0.55, 0.85, Curves.easeOutCubic);

  Animation<double> _part(double start, double end, Curve curve) =>
      _controller.drive(CurveTween(curve: Interval(start, end, curve: curve)));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Pengaturan "hapus animasi" di HP: langsung tampil di keadaan akhir.
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else if (_controller.isDismissed) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 120,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(child: CustomPaint(painter: _BurstPainter(_burst))),
        ScaleTransition(scale: _photo, child: const AccountAvatar()),
        Positioned(
          right: 24,
          bottom: 24,
          child: ScaleTransition(
            scale: _badge,
            child: CustomPaint(
              size: const Size.square(26),
              painter: _CheckPainter(
                _check,
                border: Theme.of(context).colorScheme.surface,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Lingkaran yang melebar dan percikan kecil, lalu menghilang.
class _BurstPainter extends CustomPainter {
  _BurstPainter(this.progress) : super(repaint: progress);

  static const _sparks = 12;
  static const _colors = [
    AppColors.warning,
    AppColors.sage,
    AppColors.softGold,
  ];

  final Animation<double> progress;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    if (t <= 0 || t >= 1) return;

    final center = size.center(Offset.zero);
    final radius = 32 + 26 * t;
    final fade = 1 - t;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4 * fade
        ..color = AppColors.sage.withValues(alpha: fade),
    );
    for (var i = 0; i < _sparks; i++) {
      canvas.drawCircle(
        center + Offset.fromDirection(2 * pi * i / _sparks, radius),
        i.isEven ? 3.5 : 2.5,
        Paint()
          ..color = _colors[i % _colors.length].withValues(
            alpha: min(1, fade * 2),
          ),
      );
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.progress != progress;
}

/// Centang yang digoreskan di atas lingkaran hijau.
class _CheckPainter extends CustomPainter {
  _CheckPainter(this.progress, {required this.border})
    : super(repaint: progress);

  final Animation<double> progress;
  final Color border;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    canvas
      ..drawCircle(center, size.width / 2, Paint()..color = border)
      ..drawCircle(
        center,
        size.width / 2 - 2.5,
        Paint()..color = AppColors.success,
      );

    final line = Path()
      ..moveTo(size.width * 0.32, size.height * 0.52)
      ..lineTo(size.width * 0.45, size.height * 0.64)
      ..lineTo(size.width * 0.68, size.height * 0.39);
    final metric = line.computeMetrics().single;
    canvas.drawPath(
      metric.extractPath(0, metric.length * progress.value),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_CheckPainter old) =>
      old.progress != progress || old.border != border;
}
