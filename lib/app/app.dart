import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue_device/rescue_device.dart';
import 'package:rescue_mesh_transport/mesh_transport.dart';

import '../core/security/session_proof.dart';
import '../design_system/components/key_side.dart';
import '../features/account/account.dart';
import '../features/delivery_tracking/delivery_tracking.dart';
import '../features/diagnostics/diagnostics.dart';
import '../features/mesh_status/mesh_status.dart';
import '../features/offline_maps/offline_maps.dart';
import '../features/position/position.dart';
import '../features/public_records/public_records.dart';
import '../features/shared_incidents/shared_incidents.dart';
import '../features/synchronisation/synchronisation.dart';
import '../l10n/report_travel.dart';
import '../l10n/texts.dart';
import 'app_services.dart';
import 'app_settings.dart';
import 'config/app_environment.dart';
import 'foundation/foundation_status.dart';
import 'map_places.dart';
import 'router/rescue_shell.dart';
import 'server_work.dart';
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
  late final _work = ServerWork(
    _services,
    settings: _settings,
    onUploaded: () {
      unawaited(_phoneStatus.refresh());
      _planWork();
    },
    onSynchronised: _showUpdates,
    onRecords: _showRecords,
    onMaps: _showMaps,
  );
  late final _records = switch (_services.records) {
    null => null,
    (server: _, :final openStock) => PublicRecordsController(openStock),
  };
  late final MapsController? _maps = switch (_work.maps) {
    null => null,
    final downloads => MapsController(downloads),
  };
  late final _account = switch (_services.account) {
    null => null,
    (:final keeper, :final lock) => AccountController(
      keeper: keeper,
      lock: lock,
    ),
  };
  late final _updates = switch ((_work.sync, _services.sync, _account)) {
    (final sync?, (server: _, :final openStock), _?) => UpdatesController(
      sync: sync,
      account: _services.account!.keeper,
      openStock: openStock,
    ),
    _ => null,
  };
  late final _incidents = switch ((_updates, _services.sync)) {
    (_?, (server: _, :final openStock)) => IncidentsController(
      account: _services.account!.keeper,
      openStock: openStock,
    ),
    _ => null,
  };
  late final _map = MapController(
    readMaps: () async => await _work.maps?.shown() ?? [],
  );
  late final _positions = PositionFinder(_services.device);
  late final List<MapPlace> _examplePlaces = _config.showsExamples
      ? examplePlaces(DateTime.now())
      : const [];
  StreamSubscription<void>? _internetChanges;

  /// Who was signed in when the work with the servers looked last.
  String? _session;

  /// What Android knows about the next work: whether something waits, and whether
  /// an SOS does.
  (bool, bool)? _planned;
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
    // Alerts and numbers of the last time, also without internet.
    unawaited(_records?.refresh());
    _account?.addListener(_showAccount);
    for (final source in [_records, _incidents, _account]) {
      source?.addListener(_showPlaces);
    }
    _showPlaces();
    if (_work.maps == null) unawaited(_map.refresh());
    unawaited(_account?.load());
    _internetChanges = _services.device.internetChanges.listen((_) {
      _work.internetChanged();
      if (_isVisible) unawaited(_phoneStatus.refresh());
    });
    unawaited(
      _services.device.takeWork(
        _workWhenAsked,
        // The app goes on as long as it may.
        onStop: () {},
        hasScreen: true,
      ),
    );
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
      'MapLibre': 'assets/licences/maplibre-BSD.txt',
      'noise-java': 'assets/licences/noise-java-MIT.txt',
      'Noto Sans': 'assets/licences/NotoSans-OFL.txt',
      'OpenStreetMap': 'assets/licences/openstreetmap-ODbL.txt',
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
    _positions.showApp(isVisible: true);
    _account?.showApp();
    _isVisible = true;
    _showSos();
  }

  void _stopMeasuring() {
    _measuring?.cancel();
    // An SOS gets too old also while nobody looks at the phone.
    _measuring = Timer.periodic(_hiddenCheckInterval, (_) => _showSos());
    _nearby.showApp(isVisible: false);
    _positions.showApp(isVisible: false);
    _account?.hideApp();
    _isVisible = false;
    _showSos();
    _planWork(isHiding: true);
  }

  /// Android asks for it while nobody looks at the app.
  Future<PlannedWork?> _workWhenAsked(int failures) async {
    await _work.workOnce();
    _planned = _kindOfWork;
    return _work.nextWork(isClosing: false);
  }

  (bool, bool) get _kindOfWork => (_work.hasWaiting, _work.hasUrgent);

  /// From now on Android has to send what waits. While the app is open, this is
  /// only for the case that the phone goes off.
  void _planWork({bool isHiding = false}) {
    if (!isHiding && _kindOfWork == _planned) return;
    _planned = _kindOfWork;
    unawaited(
      _services.device.planWork(_work.nextWork(isClosing: !_isVisible)),
    );
  }

  /// A round ended or began. It may have learned something about the account.
  void _showUpdates() {
    unawaited(_updates?.refresh());
    unawaited(_incidents?.refresh());
    unawaited(_account?.reread());
    _planWork();
  }

  /// The phone asked for what everybody may know. It may have got new alerts, and
  /// the names of phones that an organisation blocked.
  void _showRecords() {
    unawaited(_records?.refresh());
    unawaited(_nearby.reloadKnown());
  }

  void _showMaps() {
    _maps?.show();
    unawaited(_map.mapsChanged(_work.maps!.areas));
  }

  void _showPlaces() => _map.showPlaces(
    placesToShow(
      records: _records,
      incidents: _incidents,
      account: _account,
      examples: _examplePlaces,
    ),
  );

  void _showAccount() {
    final account = _account!;
    if (account.isLoading || account.account?.session == _session) return;
    _session = account.account?.session;
    _work.sync?.accountChanged();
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
    _work.turn(isVisible: _isVisible, hasSos: hasSos);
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
    unawaited(_internetChanges?.cancel());
    _work.dispose();
    _records?.dispose();
    _maps?.dispose();
    _map.dispose();
    _updates?.dispose();
    _incidents?.dispose();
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
        uploads: _work.uploads,
        records: _records,
        maps: _maps,
        map: _map,
        positions: _positions,
        account: _account,
        updates: _updates,
        incidents: _incidents,
      ),
    );
  }
}
