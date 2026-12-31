import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/account/account_repository.dart';
import '../../core/theme/app_colors.dart';
import '../profile/account_controller.dart';
import '../profile/google_sign_in_button.dart';
import '../shell/main_shell.dart';
import 'intro_store.dart';
import 'widgets/intro_art.dart';

const _pages = [
  (
    scene: IntroScene.quran,
    title: 'Dekat dengan\nAl-Qur\'an',
    body:
        'Baca mushaf Madinah, dengarkan murottal, dan pahami artinya lewat '
        'terjemahan dan tafsir.',
  ),
  (
    scene: IntroScene.prayer,
    title: 'Jaga Salat\ndi Mana Saja',
    body:
        'Jadwal salat mengikuti kota Anda, lengkap dengan pengingat dan arah '
        'kiblat.',
  ),
  (
    scene: IntroScene.dzikir,
    title: 'Dzikir & Doa\nSetiap Hari',
    body:
        'Bacaan harian dari Al-Qur\'an dan hadis sahih, beserta tasbih '
        'digital.',
  ),
  (
    scene: IntroScene.welcome,
    title: 'Mulai Bersama\nSalima',
    body:
        'Masuk agar bookmark tetap ada saat berganti HP. Tanpa akun pun '
        'Salima bisa dipakai.',
  ),
];

/// Perkenalan yang digeser, tampil sekali setelah aplikasi dipasang.
class IntroScreen extends ConsumerStatefulWidget {
  const IntroScreen({super.key});

  @override
  ConsumerState<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends ConsumerState<IntroScreen>
    with SingleTickerProviderStateMixin {
  final _controller = PageController();
  late final _ambient = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  );
  int _page = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _ambient.value = 1;
    } else if (_ambient.isDismissed) {
      _ambient.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _ambient.dispose();
    super.dispose();
  }

  void _goTo(int page) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpToPage(page);
      return;
    }
    unawaited(
      _controller.animateToPage(
        page,
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  void _finish() {
    if (!mounted) return;
    unawaited(ref.read(introStoreProvider).markDone());
    unawaited(
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          pageBuilder: (_, _, _) => const MainShell(),
          transitionsBuilder: (_, animation, _, child) =>
              FadeTransition(opacity: animation, child: child),
          transitionDuration: const Duration(milliseconds: 500),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final signingIn = ref.watch(accountControllerProvider);
    // Bisa sudah masuk jika aplikasi diperbarui dari versi tanpa perkenalan.
    final signedIn = ref.watch(accountProvider).value?.google != null;
    final isLast = _page == _pages.length - 1;

    final Widget primary;
    final Widget? secondary;
    if (!isLast) {
      primary = ElevatedButton(
        onPressed: () => _goTo(_page + 1),
        child: const Text('Lanjut'),
      );
      secondary = TextButton(
        onPressed: () => _goTo(_pages.length - 1),
        child: const Text('Lewati'),
      );
    } else if (signedIn && !signingIn) {
      primary = ElevatedButton(onPressed: _finish, child: const Text('Mulai'));
      secondary = null;
    } else {
      primary = GoogleSignInButton(onSignedIn: _finish);
      secondary = TextButton(
        onPressed: signingIn ? null : _finish,
        child: const Text('Mulai tanpa akun'),
      );
    }

    return PopScope(
      // Tombol kembali Android menuju halaman sebelumnya dulu.
      canPop: _page == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goTo(_page - 1);
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: PageView.builder(
                  controller: _controller,
                  itemCount: _pages.length,
                  onPageChanged: (page) => setState(() => _page = page),
                  itemBuilder: (_, index) => _IntroPage(
                    scene: _pages[index].scene,
                    title: _pages[index].title,
                    body: _pages[index].body,
                    ambient: _ambient,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 8),
                child: Column(
                  children: [
                    _Dots(current: _page, count: _pages.length),
                    const SizedBox(height: 24),
                    primary,
                    const SizedBox(height: 4),
                    // Tingginya tetap, supaya tombol utama tidak bergeser.
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: secondary,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IntroPage extends StatelessWidget {
  const _IntroPage({
    required this.scene,
    required this.title,
    required this.body,
    required this.ambient,
  });

  final IntroScene scene;
  final String title;
  final String body;
  final Animation<double> ambient;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                height: (box.maxHeight * 0.58).clamp(150.0, 360.0),
                child: IntroArt(scene: scene, ambient: ambient),
              ),
              const SizedBox(height: 24),
              Semantics(
                header: true,
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: text.headlineLarge?.copyWith(height: 1.2),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                body,
                textAlign: TextAlign.center,
                style: text.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.current, required this.count});

  final int current;
  final int count;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Halaman ${current + 1} dari $count',
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 240),
            margin: const EdgeInsets.symmetric(horizontal: 4),
            width: i == current ? 22 : 8,
            height: 8,
            decoration: BoxDecoration(
              color: i == current
                  ? AppColors.forestGreen
                  : AppColors.sage.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
      ],
    ),
  );
}
