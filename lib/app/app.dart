import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../design_system/components/key_side.dart';
import '../features/diagnostics/diagnostics.dart';
import '../l10n/texts.dart';
import 'app_services.dart';
import 'app_settings.dart';
import 'config/app_environment.dart';
import 'foundation/foundation_status.dart';
import 'router/rescue_shell.dart';
import 'silent_mode.dart';
import 'theme/rescue_theme.dart';

class RescueMeshApp extends StatefulWidget {
  const RescueMeshApp({super.key, this.config, this.services});

  /// Replaces the settings of this build in tests.
  final AppEnvironmentConfig? config;

  /// Replaces on-device storage in tests.
  final AppServices? services;

  @override
  State<RescueMeshApp> createState() => _RescueMeshAppState();
}

class _RescueMeshAppState extends State<RescueMeshApp> {
  final _foundationStatusController = FoundationStatusController();
  late final _config = widget.config ?? AppEnvironmentConfig.current;
  late final AppServices _services =
      widget.services ?? AppServices.onDevice(_config);
  late final _silentMode = SilentMode(_services.device);
  late final _settings = AppSettings(_services.settingsStore);
  late final _phoneStatus = PhoneStatusController(_services.diagnostics)
    ..addListener(_showPhoneStatus);
  late final AppLifecycleListener _lifecycle;
  Timer? _measuring;

  @override
  void initState() {
    super.initState();
    LicenseRegistry.addLicense(_fontLicences);
    // Deletes expired drafts and leftover temporary evidence on every start, not
    // only when a report is opened.
    unawaited(_services.reportingStorage.open());
    unawaited(_settings.load());
    _lifecycle = AppLifecycleListener(
      onShow: _startMeasuring,
      onHide: () => _measuring?.cancel(),
      // Returning from the phone settings, which may cover the app only partly.
      onResume: () => unawaited(_phoneStatus.refresh()),
    );
    _startMeasuring();
  }

  Stream<LicenseEntry> _fontLicences() async* {
    const files = {
      'Barlow': 'assets/fonts/Barlow-OFL.txt',
      'Noto Sans Ethiopic': 'assets/fonts/NotoSansEthiopic-OFL.txt',
    };
    final assets = DefaultAssetBundle.of(context);
    for (final MapEntry(key: font, value: file) in files.entries) {
      yield LicenseEntryWithLineBreaks([font], await assets.loadString(file));
    }
  }

  /// Measures while the app is visible and uses no battery otherwise.
  void _startMeasuring() {
    _measuring?.cancel();
    _measuring = Timer.periodic(
      const Duration(seconds: 15),
      (_) => unawaited(_phoneStatus.refresh()),
    );
    unawaited(_phoneStatus.refresh());
  }

  void _showPhoneStatus() {
    final status = _phoneStatus.status;
    if (status != null) _foundationStatusController.showPhone(status);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _measuring?.cancel();
    _phoneStatus.dispose();
    _silentMode.dispose();
    _settings.dispose();
    _foundationStatusController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_silentMode, _settings]),
    builder: (context, _) => _app(),
  );

  Widget _app() {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: _config.appTitle,
      // A bright screen gives away somebody who hides.
      themeMode: _silentMode.value ? ThemeMode.dark : _settings.display,
      theme: RescueTheme.light(),
      darkTheme: RescueTheme.night(),
      supportedLocales: RescueLocalizations.supportedLocales,
      localizationsDelegates: RescueLocalizations.localizationsDelegates,
      builder: (context, child) =>
          KeySide(isLeft: _settings.isLeftHanded, child: child!),
      home: RescueShell(
        foundationStatusController: _foundationStatusController,
        phoneStatus: _phoneStatus,
        services: _services,
        silentMode: _silentMode,
        showsExamples: _config.showsExamples,
        settings: _settings,
      ),
    );
  }
}
