import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue_mesh_transport/mesh_transport.dart';

import '../core/security/session_proof.dart';
import '../design_system/components/key_side.dart';
import '../features/account/account.dart';
import '../features/delivery_tracking/delivery_tracking.dart';
import '../features/diagnostics/diagnostics.dart';
import '../features/mesh_status/mesh_status.dart';
import '../features/server_upload/server_upload.dart';
import '../l10n/report_travel.dart';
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
  late final _travel = switch (_config.centreKey) {
    null => ReportTravel.staysHere,
    _ when _config.usesProductionData => ReportTravel.forReal,
    _ when _services.upload == null => ReportTravel.nearbyInPractice,
    _ => ReportTravel.inPractice,
  };
  late final _silentMode = SilentMode(_services.device);
  late final _settings = AppSettings(_services.settingsStore);
  late final _phoneStatus = PhoneStatusController(_services.diagnostics)
    ..addListener(_showPhoneStatus);
  late final _reports = ReportsController(openTracking: _services.openTracking)
    ..addListener(_showSos);
  late final _nearby = NearbyPhonesController(
    transport: _services.transport,
    sessions: _services.sessions,
    prover: SessionProver(_services.identities),
    openKnownPhones: _services.openKnownPhones,
    openStock: _services.openMessageStock,
    readDevice: _services.device.read,
    // An exercise must never reach phones that are used for real.
    network: 'org.rescuemesh.${_config.environment.name}',
    profile: _config.allowsExerciseLabels
        ? SearchProfile.exercise
        : SearchProfile.normal,
    notice: _searchNotice,
  )..addListener(_showNearby);
  late final _uploads = switch (_services.upload) {
    null => null,
    (:final server, :final openStock) => ServerUploads(
      server: server,
      openStock: openStock,
      readInternet: () async => (await _services.device.read()).internet,
      onChange: () => unawaited(_phoneStatus.refresh()),
    ),
  };
  late final _account = switch (_services.account) {
    null => null,
    (:final keeper, :final lock) => AccountController(
      keeper: keeper,
      lock: lock,
    ),
  };
  bool _isVisible = false;
  late final AppLifecycleListener _lifecycle;
  static const _hiddenCheckInterval = Duration(minutes: 15);

  Timer? _measuring;

  @override
  void initState() {
    super.initState();
    LicenseRegistry.addLicense(_licences);
    // Deletes expired drafts and leftover temporary evidence on every start, not
    // only when a report is opened.
    unawaited(_services.reportingStorage.open());
    _settings.addListener(_turnSearch);
    unawaited(_settings.load());
    unawaited(_reports.load());
    unawaited(_account?.load());
    _lifecycle = AppLifecycleListener(
      onShow: _startMeasuring,
      onHide: _stopMeasuring,
      // Returning from the phone settings, which may cover the app only partly.
      onResume: () {
        unawaited(_phoneStatus.refresh());
        unawaited(_nearby.refresh());
      },
    );
    _startMeasuring();
  }

  /// Flutter adds those of its own packages.
  Stream<LicenseEntry> _licences() async* {
    const files = {
      'Barlow': 'assets/fonts/Barlow-OFL.txt',
      'Noto Sans Ethiopic': 'assets/fonts/NotoSansEthiopic-OFL.txt',
      'noise-java': 'assets/licences/noise-java-MIT.txt',
    };
    final assets = DefaultAssetBundle.of(context);
    for (final MapEntry(key: name, value: file) in files.entries) {
      yield LicenseEntryWithLineBreaks([name], await assets.loadString(file));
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
    _nearby.showApp(isVisible: true);
    _account?.showApp();
    _isVisible = true;
    _showSos();
  }

  void _stopMeasuring() {
    _measuring?.cancel();
    // An SOS gets too old also while nobody looks at the phone.
    _measuring = Timer.periodic(_hiddenCheckInterval, (_) => _showSos());
    _nearby.showApp(isVisible: false);
    _account?.hideApp();
    _isVisible = false;
    _showSos();
  }

  void _showPhoneStatus() {
    final status = _phoneStatus.status;
    if (status != null) _foundationStatusController.showPhone(status);
    // The storage may work again, and an SOS gets too old without a change.
    if (_reports.hasFailed) unawaited(_reports.load());
    _showSos();
  }

  /// An SOS looks for a way also while nobody looks at the phone.
  void _showSos() {
    final hasSos = _reports.activeSos(DateTime.now()) != null;
    _nearby.hurry(isUrgent: hasSos);
    _uploads?.turn(isOn: _isVisible || hasSos);
  }

  void _showNearby() =>
      _foundationStatusController.showNearby(_nearby.connected);

  void _turnSearch() => _nearby.turn(isOn: _settings.searchesForPhones);

  /// In the language of the phone. The app itself may not be on the screen.
  BackgroundNotice _searchNotice() {
    final texts = lookupRescueLocalizations(
      basicLocaleListResolution(
        WidgetsBinding.instance.platformDispatcher.locales,
        RescueLocalizations.supportedLocales,
      ),
    );
    return BackgroundNotice(
      channel: texts.nearbyNoticeKind,
      title: texts.nearbyNoticeTitle,
      text: switch (_travel) {
        ReportTravel.staysHere => texts.nearbyNoticeText,
        ReportTravel.nearbyInPractice => texts.travelNoticeText,
        _ => texts.onlineNoticeText,
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _measuring?.cancel();
    _uploads?.dispose();
    _account?.dispose();
    _phoneStatus.dispose();
    _reports.dispose();
    _nearby.dispose();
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
      builder: (context, child) => ReportTravelScope(
        travel: _travel,
        child: KeySide(isLeft: _settings.isLeftHanded, child: child!),
      ),
      home: RescueShell(
        foundationStatusController: _foundationStatusController,
        phoneStatus: _phoneStatus,
        services: _services,
        silentMode: _silentMode,
        showsExamples: _config.showsExamples,
        settings: _settings,
        nearby: _nearby,
        uploads: _uploads,
        account: _account,
      ),
    );
  }
}
