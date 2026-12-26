import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;

import 'config/app_environment.dart';
import 'foundation/foundation_status.dart';
import 'localization/rescue_localizations.dart';
import 'router/rescue_shell.dart';
import 'theme/rescue_theme.dart';

class RescueMeshApp extends StatefulWidget {
  const RescueMeshApp({super.key});

  @override
  State<RescueMeshApp> createState() => _RescueMeshAppState();
}

class _RescueMeshAppState extends State<RescueMeshApp> {
  ThemeMode _themeMode = ThemeMode.light;
  late final FoundationStatusController _foundationStatusController =
      FoundationStatusController();

  @override
  void dispose() {
    _foundationStatusController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: AppEnvironmentConfig.current.appTitle,
      themeMode: _themeMode,
      theme: RescueTheme.light(),
      darkTheme: RescueTheme.night(),
      highContrastTheme: RescueTheme.highContrast(),
      supportedLocales: RescueLocalizations.supportedLocales,
      localizationsDelegates: const [
        RescueLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: RescueShell(
        foundationStatusController: _foundationStatusController,
        onThemeChanged: (mode) => setState(() => _themeMode = mode),
      ),
    );
  }
}
