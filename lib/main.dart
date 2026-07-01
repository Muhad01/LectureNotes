import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'services/settings.dart';
import 'services/storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppSettings.init();
  await LectureStore.init();
  await LectureStore.recoverInterrupted();
  runApp(const LectureNotesApp());
}

class LectureNotesApp extends StatelessWidget {
  const LectureNotesApp({super.key});

  // Chalkboard green with a warm chalk-yellow accent.
  static const _seed = Color(0xFF1E5A4E);

  ThemeData _theme(Brightness b) {
    final scheme = ColorScheme.fromSeed(seedColor: _seed, brightness: b).copyWith(
      tertiary: const Color(0xFFE8B84A),
    );
    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      appBarTheme: AppBarTheme(backgroundColor: scheme.surface, scrolledUnderElevation: 1),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Lecture Notes',
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      home: const HomeScreen(),
    );
  }
}
