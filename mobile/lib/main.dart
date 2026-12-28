import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/app_theme.dart';
import 'features/splash/splash_screen.dart';
import 'features/quran/presentation/screens/qcf_test_screen.dart';

void main() {
  runApp(
    const ProviderScope(
      child: SalimaApp(),
    ),
  );
}

class SalimaApp extends StatelessWidget {
  const SalimaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      // home: const SplashScreen(),
      home: const QcfTestScreen(),
    );
  }
}