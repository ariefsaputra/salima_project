import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/mosque_scene.dart';
import '../shell/main_shell.dart';
import 'widgets/splash_logo.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 1800), _openApp);
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  void _openApp() {
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (_, _, _) => const MainShell(),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
        transitionDuration: const Duration(milliseconds: 500),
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
