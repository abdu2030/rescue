import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:rescue_device/device_reading.dart';

import '../../core/position/position.dart';
import '../../core/protocol/incident_payload.dart';
import '../../design_system/components/action_bar.dart';
import '../../design_system/components/page_scaffold.dart';
import '../../design_system/components/reading_place.dart';
import '../../design_system/components/rescue_app_bar.dart';
import '../../design_system/components/sos_key.dart';
import '../../design_system/components/status_line.dart';
import '../../design_system/components/switch_band.dart';
import '../../design_system/components/touch_pause.dart';
import '../../design_system/tokens/rescue_icons.dart';
import '../../design_system/tokens/rescue_space.dart';
import '../../l10n/texts.dart';
import '../../features/account/account.dart';
import '../../features/alerts/alerts.dart';
import '../../features/assignments/assignments.dart';
import '../../features/delivery_tracking/delivery_tracking.dart';
import '../../features/diagnostics/diagnostics.dart';
import '../../features/emergency_home/emergency_home.dart';
import '../../features/emergency_numbers/emergency_numbers.dart';
import '../../features/incident_reporting/incident_reporting.dart';
import '../../features/mesh_status/mesh_status.dart';
import '../../features/offline_maps/offline_maps.dart';
import '../../features/onboarding/onboarding.dart';
import '../../features/position/position.dart';
import '../../features/public_records/public_records.dart';
import '../../features/server_upload/server_upload.dart';
import '../../features/settings/settings.dart';
import '../../features/shared_incidents/shared_incidents.dart';
import '../../features/synchronisation/synchronisation.dart';
import '../app_services.dart';
import '../app_settings.dart';
import '../foundation/foundation_status.dart';
import '../foundation/foundation_status_bar.dart';
import '../silent_mode.dart';
import 'user_role.dart';

class RescueShell extends StatefulWidget {
  const RescueShell({
    super.key,
    required this.foundationStatusController,
    required this.phoneStatus,
    required this.services,
    required this.silentMode,
    required this.showsExamples,
    required this.settings,
    required this.nearby,
    required this.uploads,
    required this.records,
    required this.maps,
    required this.map,
    required this.positions,
    required this.account,
    required this.updates,
    required this.incidents,
  });

  final FoundationStatusController foundationStatusController;
  final PhoneStatusController phoneStatus;
  final AppServices services;
  final SilentMode silentMode;

  /// Until organisations share something, everybody outside development sees
  /// what a guest sees.
  final bool showsExamples;
  final AppSettings settings;
  final NearbyPhonesController nearby;

  /// Null when this version knows no server.
  final ServerUploads? uploads;

  /// Null when this version knows no server that it could believe.
  final PublicRecordsController? records;

  /// Null in the same case.
  final MapsController? maps;

  /// The map also works for somebody who saved none, as a list.
  final MapController map;
  final PositionFinder positions;

  /// Null in the same case.
  final AccountController? account;

  /// Null in the same case.
  final UpdatesController? updates;

  /// Null in the same case.
  final IncidentsController? incidents;

  @override
  State<RescueShell> createState() => _RescueShellState();
}

class _RescueShellState extends State<RescueShell> {
  /// Pages open above the bar at the bottom, so that the SOS key stays.
  final _pages = GlobalKey<NavigatorState>();

  /// Its page needs no key for another one.
  bool _isSosOpen = false;
  bool _hasOpenPage = false;
  UserRole _role = UserRole.guest;
  int _index = 0;
  late final _examples = exampleAlerts(DateTime.now());
  late final StreamSubscription<String> _placeLinks;

  @override
  void initState() {
    super.initState();
    _placeLinks = widget.services.device.placeLinks.listen(_openPlaceLink);
  }

  @override
  void dispose() {
    unawaited(_placeLinks.cancel());
    super.dispose();
  }

  List<_NavItem> _items(RescueLocalizations texts) => switch (_role) {
    UserRole.guest => [
      _NavItem(texts.navHome, RescueIcons.home),
      _NavItem(texts.navMap, RescueIcons.map),
      _NavItem(texts.navReports, RescueIcons.reports),
      _NavItem(texts.navSafety, RescueIcons.safety),
    ],
    UserRole.responder => [
      _NavItem(texts.navTasks, RescueIcons.task),
      _NavItem(texts.navMap, RescueIcons.map),
      _NavItem(texts.navAlerts, RescueIcons.warning),
      _NavItem(texts.navNetwork, RescueIcons.network),
    ],
    UserRole.coordinator => [
      _NavItem(texts.navReports, RescueIcons.reports),
      _NavItem(texts.navMap, RescueIcons.map),
      _NavItem(texts.navTeams, RescueIcons.people),
      _NavItem(texts.navAlerts, RescueIcons.warning),
    ],
    _ => [
      _NavItem(texts.navHome, RescueIcons.home),
      _NavItem(texts.navMap, RescueIcons.map),
      _NavItem(texts.navReports, RescueIcons.reports),
      _NavItem(texts.navAlerts, RescueIcons.warning),
    ],
  };

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final items = _items(texts);
    final screens = _screens();
    final selected = _index.clamp(0, items.length - 1);
    final showsSosField =
        !_hasOpenPage && screens[selected] is EmergencyHomeScreen;
    return PopScope(
      canPop: !_hasOpenPage,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _pages.currentState!.maybePop();
      },
      child: Scaffold(
        body: ReadingPlace(
          ReadingPlace.page,
          child: NotificationListener<NavigationNotification>(
            onNotification: (notification) {
              if (notification.canHandlePop != _hasOpenPage) {
                setState(() => _hasOpenPage = notification.canHandlePop);
              }
              return false;
            },
            child: Navigator(
              key: _pages,
              pages: [MaterialPage(child: _start(context, screens, selected))],
              onDidRemovePage: (_) {},
            ),
          ),
        ),
        bottomNavigationBar: CornerKeyBar(
          sosKey: showsSosField
              ? null
              : ReadingPlace(ReadingPlace.sos, child: _sosKey()),
          child: ReadingPlace(
            ReadingPlace.places,
            child: NavigationBar(
              selectedIndex: selected,
              onDestinationSelected: _select,
              destinations: [
                for (final item in items)
                  NavigationDestination(
                    tooltip: item.label,
                    icon: Icon(item.icon),
                    label: item.label,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _start(BuildContext context, List<Widget> screens, int selected) {
    final texts = context.texts;
    return Scaffold(
      // Without height. It colours the ground behind the clock of the phone.
      appBar: AppBar(
        toolbarHeight: 0,
        backgroundColor: StatusLine.groundOf(context),
        shape: const Border(),
      ),
      body: Column(
        children: [
          ReadingPlace(
            ReadingPlace.status,
            child: Column(
              children: [
                FoundationStatusBar(
                  controller: widget.foundationStatusController,
                  onTap: _openReadiness,
                  actions: [
                    if (widget.showsExamples)
                      IconButton(
                        tooltip: texts.roleChange,
                        icon: const Icon(RescueIcons.changeRole),
                        onPressed: _showRoleSheet,
                      ),
                    IconButton(
                      tooltip: texts.navMore,
                      icon: const Icon(RescueIcons.menu),
                      onPressed: _openMenu,
                    ),
                  ],
                ),
                ValueListenableBuilder(
                  valueListenable: widget.silentMode,
                  builder: (context, isSilent, _) => isSilent
                      ? SwitchBand(
                          icon: RescueIcons.silent,
                          title: texts.silentTitle,
                          note: texts.silentOnNote,
                          value: true,
                          onChanged: (on) => widget.silentMode.turn(on: on),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
          Expanded(
            child: IndexedStack(index: selected, children: screens),
          ),
        ],
      ),
    );
  }

  void _select(int index) {
    _pages.currentState!.popUntil((route) => route.isFirst);
    setState(() => _index = index);
  }

  List<Widget> _screens() => switch (_role) {
    UserRole.guest => [_home(), _mapPage(), _reports(), const SafetyScreen()],
    UserRole.responder => [
      const AssignmentInboxScreen(),
      _mapPage(),
      _alerts(),
      MeshScreen(
        nearby: widget.nearby,
        onSearch: _turnSearch,
        openPermissions: _openPermissions,
        onReadiness: _openReadiness,
      ),
    ],
    UserRole.coordinator => [
      const CoordinatorIncidentsScreen(),
      _mapPage(),
      const TeamsScreen(),
      _alerts(),
    ],
    _ => [_home(), _mapPage(), _reports(), _alerts()],
  };

  Widget _home() => EmergencyHomeScreen(
    showsExamples: widget.showsExamples,
    activeSos: ActiveSosBand(
      openTracking: widget.services.openTracking,
      phone: widget.phoneStatus,
      position: _positionTools,
    ),
    callRow: _callRow(_open),
    alerts: _withRecords(
      (records) => ActiveAlerts(
        alerts: records.alerts,
        onAll: _openAlerts,
        onMap: _showMap,
      ),
    ),
    sosField: _sosField(_openSos),
    onReport: (type) => _openReportFlow(type: type),
  );

  /// Shows also what the phone learns while the page is open.
  Widget _withRecords(Widget Function(PublicRecords records) build) =>
      switch (widget.records) {
        null => build(const PublicRecords()),
        final controller => ListenableBuilder(
          listenable: controller,
          builder: (context, _) => build(controller.records),
        ),
      };

  Widget _callRow(Future<void> Function(Widget page) open) =>
      _withRecords((records) {
        final list = bundledEmergencyNumbers.orNewer(records.numbers);
        return CallRow(
          list: list,
          openDialer: widget.services.device.openDialer,
          onAbout: () => open(EmergencyNumbersPage(list: list)),
        );
      });

  Widget _mapPage() => MapScreen(tools: _mapTools);

  PositionTools get _positionTools => PositionTools(
    finder: widget.positions,
    choosePin: (start) => _openFor<Position>(
      PinPage(tools: _mapTools, start: (start ?? widget.map.here)?.point),
    ),
    openSettings: widget.services.device.openSettings,
  );

  MapTools get _mapTools => MapTools(
    controller: widget.map,
    draw: widget.services.drawMap,
    headingAt: (at) => widget.services.device.headingAt(
      latitude: at.latitude,
      longitude: at.longitude,
    ),
    position: _positionTools,
    share: widget.services.device.shareText,
    open: _openFor,
    onMap: _showMap,
    onSavedMaps: _openMaps,
    onEmergency: (place) {
      final (:organisationId, :incidentId) = place.emergency!;
      _openIncident(organisationId, incidentId);
    },
    onUnlock: () => _open(_accountPage(widget.account!)),
  );

  /// Everybody has the map second. A task below it stays open.
  void _showMap() => _isTaskOpen
      ? _open(
          Scaffold(
            appBar: RescueAppBar(context.texts.navMap),
            body: _mapPage(),
          ),
        )
      : _select(1);

  /// A link in another app. It only shows a point, whoever sent it. What somebody
  /// was doing stays below it.
  void _openPlaceLink(String link) => unawaited(switch (pointIn(link)) {
    null => findPoint(_mapTools, text: link),
    final point => _open(PointPage(point, tools: _mapTools, isShared: true)),
  });

  Widget _alerts() => _withRecords(
    (records) => AlertsScreen(
      alerts: [...records.alerts, if (widget.showsExamples) ..._examples],
      canReceive: widget.records != null,
      checkedAt: records.fetchedAt,
      onMap: _showMap,
    ),
  );

  void _openAlerts() => _open(
    Scaffold(appBar: RescueAppBar(context.texts.navAlerts), body: _alerts()),
  );

  VoidCallback? get _openMaps => switch (widget.maps) {
    null => null,
    final controller => () => _open(SavedMapsScreen(controller: controller)),
  };

  Widget _reports() => ReportsScreen(
    openTracking: widget.services.openTracking,
    onContinueReport: (draftId) => _openReportFlow(draftId: draftId),
    position: _positionTools,
  );

  Future<void> _open(Widget screen) async {
    await _openFor<void>(screen);
    await _checkPhone();
  }

  /// For a page that returns something. A link from another app can come during a
  /// task. Then its page lies above the task, and the SOS key stays in reach.
  Future<T?> _openFor<T>(Widget screen) => _isTaskOpen
      ? Navigator.of(context).push(
          MaterialPageRoute<T>(
            builder: (_) => _isSosOpen
                ? screen
                : Scaffold(
                    body: screen,
                    bottomNavigationBar: CornerKeyBar(
                      sosKey: _sosKey(),
                      child: const SizedBox.shrink(),
                    ),
                  ),
          ),
        )
      : _pages.currentState!.push(MaterialPageRoute<T>(builder: (_) => screen));

  bool get _isTaskOpen => Navigator.of(context).canPop();

  /// Covers the bar at the bottom. Only for a task that must not be left by
  /// accident.
  Future<void> _openTask(Widget screen) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => screen));
    await _checkPhone();
  }

  /// The number of waiting reports may have changed.
  Future<void> _checkPhone() async {
    if (mounted) await widget.phoneStatus.refresh();
  }

  void _openMenu() => _open(
    ListenableBuilder(
      listenable: widget.settings,
      builder: (context, _) => MenuScreen(
        display: widget.settings.display,
        onDisplay: widget.settings.showAs,
        isLeftHanded: widget.settings.isLeftHanded,
        onLeftHanded: (isLeft) => widget.settings.useHand(isLeft: isLeft),
        isNotKept: widget.settings.isNotKept,
        onAlerts: widget.records == null ? null : _openAlerts,
        onMaps: _openMaps,
        onPrivacy: _openPrivacy,
        onReadiness: _openReadiness,
        onAccess: switch (widget.account) {
          null => null,
          final account => () => _open(_accountPage(account)),
        },
      ),
    ),
  );

  Widget _accountPage(AccountController account) => switch (widget.updates) {
    null => AccountScreen(controller: account),
    final updates => ListenableBuilder(
      listenable: updates,
      builder: (context, _) => AccountScreen(
        controller: account,
        hasWaiting: updates.hasWaiting,
        onUpdates: _openUpdates,
        onIncidents: _openIncidents,
      ),
    ),
  };

  /// For what an organisation shares. It locks together with the account.
  Future<void> _openShared(Widget page) =>
      _open(LockedPage(account: widget.account!, child: page));

  void _openUpdates() => _openShared(
    ListenableBuilder(
      listenable: widget.settings,
      builder: (context, _) => UpdatesScreen(
        controller: widget.updates!,
        usesLittleData: widget.settings.usesLittleData,
        onLittleData: (isOn) => widget.settings.useLittleData(isOn: isOn),
        onIncident: _openIncident,
        describeChange: (context, command) =>
            switch (IncidentChange.read(command.payload)) {
              null => const [],
              final change => changeLines(context, change, DateTime.now()),
            },
      ),
    ),
  );

  void _openIncidents() => _openShared(
    IncidentsScreen(
      controller: widget.incidents!,
      onIncident: (incident) =>
          _openIncident(incident.organisation.organisationId, incident.id),
    ),
  );

  void _openIncident(String organisationId, String incidentId) => _openShared(
    IncidentPage(
      controller: widget.incidents!,
      organisationId: organisationId,
      incidentId: incidentId,
      onOpen: _openShared,
      onUpdates: _openUpdates,
      choosePoint: (start) => _openFor<Position>(
        LockedPage(
          account: widget.account!,
          child: PinPage(tools: _mapTools, start: start),
        ),
      ),
      onMap: () {
        final pin = widget.map.places
            .where((it) => it.emergency?.incidentId == incidentId)
            .firstOrNull;
        if (pin != null) widget.map.choose(pin);
        _showMap();
      },
    ),
  );

  void _openPrivacy() {
    const policy = EvidencePolicy();
    _open(
      ListenableBuilder(
        listenable: widget.settings,
        builder: (context, _) => PrivacyPage(
          keepsDraftsFor: policy.unfinishedDraftLifetime,
          keepsFilesFor: policy.closedReportEvidenceLifetime,
          hasAlerts: widget.records != null,
          hasAccounts: widget.account != null,
          sosPosition: widget.settings.sosPosition,
          onSosPosition: _openSosPosition,
          onMyReports: _openMyReports,
        ),
      ),
    );
  }

  void _openSosPosition() => _open(
    ListenableBuilder(
      listenable: widget.settings,
      builder: (context, _) => SosPositionPage(
        choice: widget.settings.sosPosition,
        onChoice: widget.settings.giveInSos,
      ),
    ),
  );

  void _openReadiness() => _open(
    ReadinessScreen(
      controller: widget.phoneStatus,
      readNearby: () => (
        state: widget.nearby.reading?.state,
        isOn: widget.nearby.isOn,
        connected: widget.nearby.connected,
        problem: widget.nearby.problem,
      ),
      readServer: () => switch (widget.uploads) {
        null => null,
        final it => (
          answeredAt: it.answeredAt,
          problem: it.problem,
          nextTryAt: it.nextTryAt,
        ),
      },
      onMyReports: _openMyReports,
      givesPosition: widget.settings.sosPosition != PositionChoice.none,
      askForPosition: widget.services.device.askForPosition,
      onNearbyPhones: _openNearbyPhones,
    ),
  );

  void _openNearbyPhones() => _open(
    NearbyPhonesPage(
      controller: widget.nearby,
      onSearch: _turnSearch,
      openPermissions: _openPermissions,
    ),
  );

  void _turnSearch(bool isOn) => widget.settings.searchForPhones(isOn: isOn);

  Future<bool> _openPermissions() =>
      widget.services.device.openSettings(SettingsPage.app);

  Future<void> _openSos() async {
    _isSosOpen = true;
    await _openTask(
      ValueListenableBuilder(
        valueListenable: widget.silentMode,
        builder: (context, isSilent, _) => SosScreen(
          openServices: widget.services.reportingStorage.open,
          follow: _follow,
          position: _positionTools,
          readPositionChoice: widget.settings.readSosPosition,
          callRow: _callRow(_openTask),
          isSilent: isSilent,
          onSilent: (on) => widget.silentMode.turn(on: on),
        ),
      ),
    );
    _isSosOpen = false;
  }

  /// The pages that save something do not know how it travels.
  Widget _follow(
    String? incidentId,
    Widget Function(({String? proven, Widget way})? way) build,
  ) => IncidentFollower(
    openTracking: widget.services.openTracking,
    incidentId: incidentId,
    build: build,
  );

  Widget _sosKey() => SosKey(_sosWords(), onTap: _askForSos, onSos: _openSos);

  Widget _sosField(VoidCallback onSos, {bool needsSecondTap = true}) =>
      ListenableBuilder(
        listenable: widget.foundationStatusController,
        builder: (context, _) => SosField(
          _sosWords(fieldNeedsSecondTap: needsSecondTap),
          onSos: onSos,
          needsSecondTap: needsSecondTap,
        ),
      );

  /// [fieldNeedsSecondTap] is null for the key.
  SosWords _sosWords({bool? fieldNeedsSecondTap}) {
    final texts = context.texts;
    final status = widget.foundationStatusController.snapshot;
    return SosWords(
      name: texts.sosTitle,
      action: fieldNeedsSecondTap ?? true ? texts.sosHold : texts.sosTapOrHold,
      note: status.sync == SyncActivity.blocked
          ? texts.sosNoteCannotSave
          : texts.sosNote,
      keepHolding: texts.sosKeepHolding,
      tapAgain: texts.sosTapAgain,
      tapHint: switch (fieldNeedsSecondTap) {
        null => texts.sosKeyHint,
        true => texts.sosTapHint,
        false => texts.sosTapOnceHint,
      },
      holdHint: texts.sosHoldHint,
    );
  }

  /// For people who tap the key instead of holding it. It is easy to touch by
  /// accident, so a tap only opens the large field.
  Future<void> _askForSos() async {
    final texts = context.texts;
    final isWanted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      // The second of two quick taps would close it again.
      isDismissible: false,
      // Holding the field must not move it.
      enableDrag: false,
      sheetAnimationStyle: const AnimationStyle(
        duration: Duration(milliseconds: 150),
      ),
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(RescueSpace.edge),
            // It moves past the key while the field opens.
            child: TouchPause(
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context),
                child: Text(texts.sosNotNow),
              ),
            ),
          ),
          _sosField(() => Navigator.pop(context, true), needsSecondTap: false),
        ],
      ),
    );
    if (mounted && (isWanted ?? false)) unawaited(_openSos());
  }

  void _openReportFlow({String? draftId, IncidentType? type}) => _openTask(
    ReportFlowScreen(
      openServices: widget.services.reportingStorage.open,
      follow: _follow,
      position: _positionTools,
      sosKey: _sosKey(),
      draftId: draftId,
      type: type,
    ),
  );

  void _openMyReports() => _open(
    Scaffold(appBar: RescueAppBar(context.texts.myReports), body: _reports()),
  );

  void _showRoleSheet() {
    final texts = context.texts;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: MovingInk(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    texts.roleViewAs,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                RadioGroup<UserRole>(
                  groupValue: _role,
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() {
                      _role = value;
                      _index = 0;
                    });
                    Navigator.pop(context);
                  },
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final role in UserRole.values)
                        RadioListTile<UserRole>(
                          value: role,
                          title: Text(role.label(texts)),
                          subtitle: Text(role.note(texts)),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem {
  const _NavItem(this.label, this.icon);

  final String label;
  final IconData icon;
}
