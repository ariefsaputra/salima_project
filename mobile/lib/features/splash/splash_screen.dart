import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/mosque_scene.dart';
import '../intro/intro_screen.dart';
import '../intro/intro_store.dart';
import '../shell/main_shell.dart';
import 'widgets/splash_logo.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  late final Timer _timer;

  /// Dibaca selagi splash tampil, supaya tidak menambah waktu tunggu.
  late final Future<bool> _introDone;

  @override
  void initState() {
    super.initState();
    _introDone = ref.read(introStoreProvider).isDone();
    _timer = Timer(const Duration(milliseconds: 1800), _openApp);
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  Future<void> _openApp() async {
    final introDone = await _introDone;
    if (!mounted) return;

    unawaited(
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          pageBuilder: (_, _, _) =>
              introDone ? const MainShell() : const IntroScreen(),
          transitionsBuilder: (_, animation, _, child) =>
              FadeTransition(opacity: animation, child: child),
          transitionDuration: const Duration(milliseconds: 500),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFE3EBE4), AppColors.warmIvory, AppColors.cream],
            stops: [0, 0.5, 0.8],
          ),
        ),
        child: Column(
          children: [
            Expanded(
              flex: 6,
              child: SafeArea(
                bottom: false,
                child: Center(
                  child: TweenAnimationBuilder(
                    tween: Tween(begin: 0.0, end: 1.0),
                    duration: const Duration(milliseconds: 900),
                    curve: Curves.easeOut,
                    builder: (_, value, child) =>
                        Opacity(opacity: value, child: child),
                    child: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SplashLogo(),
                    ),
                  ),
                ),
              ),
            ),
            const Expanded(
              flex: 5,
              child: MosqueScene(alignment: 0.56, scale: 0.88, showWaves: true),
            ),
          ],
        ),
      ),
    );
  }
}
