import 'package:flutter/material.dart';

import 'data/app_state.dart';
import 'screens/auth.dart';
import 'theme.dart';

void main() => runApp(const ClearFlowApp());

class ClearFlowApp extends StatelessWidget {
  const ClearFlowApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: AppState.instance.themeMode,
      builder: (context, mode, _) => MaterialApp(
        title: 'ClearFlow',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: mode,
        home: const SplashScreen(),
      ),
    );
  }
}
