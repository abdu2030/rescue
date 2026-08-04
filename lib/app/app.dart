import 'package:flutter/material.dart';

import 'config/app_environment.dart';

import 'router/rescue_shell.dart';
import 'theme/rescue_theme.dart';

class RescueMeshApp extends StatefulWidget {
  const RescueMeshApp({super.key});

  @override
  State<RescueMeshApp> createState() => _RescueMeshAppState();
}

class _RescueMeshAppState extends State<RescueMeshApp> {
  ThemeMode _themeMode = ThemeMode.light;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: AppEnvironmentConfig.current.appTitle,
      themeMode: _themeMode,
      theme: RescueTheme.light(),
      darkTheme: RescueTheme.night(),
      highContrastTheme: RescueTheme.highContrast(),
      home: RescueShell(
        onThemeChanged: (mode) => setState(() => _themeMode = mode),
      ),
    );
  }
}
