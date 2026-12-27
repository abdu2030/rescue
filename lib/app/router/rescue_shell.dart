import 'package:material_ui/material_ui.dart';

import '../../design_system/components/action_bar.dart';
import '../../design_system/components/rescue_app_bar.dart';
import '../../design_system/components/sos_key.dart';
import '../../design_system/components/status_line.dart';
import '../../design_system/tokens/rescue_icons.dart';
import '../../design_system/tokens/rescue_space.dart';
import '../../l10n/texts.dart';
import '../../features/alerts/alerts.dart';
import '../../features/assignments/assignments.dart';
import '../../features/delivery_tracking/delivery_tracking.dart';
import '../../features/diagnostics/diagnostics.dart';
import '../../features/emergency_home/emergency_home.dart';
import '../../features/incident_reporting/incident_reporting.dart';
import '../../features/mesh_status/mesh_status.dart';
import '../../features/offline_maps/offline_maps.dart';
import '../../features/onboarding/onboarding.dart';
import '../../features/settings/settings.dart';
import '../app_services.dart';
import '../foundation/foundation_status.dart';
import '../foundation/foundation_status_bar.dart';
import 'user_role.dart';

class RescueShell extends StatefulWidget {
  const RescueShell({
    super.key,
    required this.foundationStatusController,
    required this.phoneStatus,
    required this.services,
    required this.showsExamples,
    required this.onThemeChanged,
  });

  final FoundationStatusController foundationStatusController;
  final PhoneStatusController phoneStatus;
  final AppServices services;

  /// Until registration exists, everybody outside development is a guest.
  final bool showsExamples;
  final ValueChanged<ThemeMode> onThemeChanged;

  @override
  State<RescueShell> createState() => _RescueShellState();
}

class _RescueShellState extends State<RescueShell> {
  /// Pages open above the bar at the bottom, so that the SOS key stays.
  final _pages = GlobalKey<NavigatorState>();
  bool _hasOpenPage = false;
  UserRole _role = UserRole.guest;
  int _index = 0;

  List<_NavItem> _items(RescueLocalizations texts) => switch (_role) {
    UserRole.guest => [
      _NavItem(texts.navHome, RescueIcons.home),
      _NavItem(texts.navReport, RescueIcons.emergency),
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
        body: NotificationListener<NavigationNotification>(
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
        bottomNavigationBar: CornerKeyBar(
          sosLabel: texts.sosTitle,
          onSos: showsSosField ? null : _askForSos,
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
          FoundationStatusBar(
            controller: widget.foundationStatusController,
            onTap: _openReadiness,
            actions: [
              IconButton(
                tooltip: texts.unlockTitle,
                icon: const Icon(RescueIcons.lock),
                onPressed: () => _open(
                  SecureUnlockScreen(showsExamples: widget.showsExamples),
                ),
              ),
              if (widget.showsExamples)
                IconButton(
                  tooltip: texts.roleChange,
                  icon: const Icon(RescueIcons.changeRole),
                  onPressed: _showRoleSheet,
                ),
              if (_role != UserRole.guest)
                IconButton(
                  tooltip: texts.navMore,
                  icon: const Icon(RescueIcons.menu),
                  onPressed: _openMore,
                ),
            ],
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
    UserRole.guest => [
      _home(),
      EmergencyTypeStep(onSelected: (_) => _openReportFlow()),
      const SafetyScreen(),
    ],
    UserRole.responder => [
      const AssignmentInboxScreen(),
      const MapScreen(showTeams: true),
      const AlertsScreen(),
      MeshScreen(onReadiness: _openReadiness),
    ],
    UserRole.coordinator => [
      const CoordinatorIncidentsScreen(),
      const CoordinatorMapScreen(),
      const TeamsScreen(),
      const AlertsScreen(),
    ],
    _ => [
      _home(),
      const MapScreen(showTeams: false),
      _reports(),
      const AlertsScreen(),
    ],
  };

  Widget _home() => EmergencyHomeScreen(
    showsExamples: widget.showsExamples,
    sosField: _sosField(_openSos),
    onReport: _openReportFlow,
    onMyReports: _openMyReports,
    onReadiness: _openReadiness,
  );

  Widget _reports() => ReportsScreen(
    openTracking: widget.services.openTracking,
    onContinueReport: _openReportFlow,
  );

  Future<void> _open(Widget screen) => _push(_pages.currentState!, screen);

  /// Covers the bar at the bottom. Only for a task that must not be left by
  /// accident.
  Future<void> _openTask(Widget screen) => _push(Navigator.of(context), screen);

  Future<void> _push(NavigatorState navigator, Widget screen) async {
    await navigator.push(MaterialPageRoute<void>(builder: (_) => screen));
    // The number of waiting reports may have changed.
    if (mounted) await widget.phoneStatus.refresh();
  }

  void _openMore() => _open(
    Scaffold(
      appBar: RescueAppBar(context.texts.navMore),
      body: MoreScreen(
        isGuest: _role == UserRole.guest,
        onTheme: widget.onThemeChanged,
        onReadiness: _openReadiness,
        open: _open,
      ),
    ),
  );

  void _openReadiness() => _open(
    ReadinessScreen(
      controller: widget.phoneStatus,
      onMyReports: _openMyReports,
    ),
  );

  void _openSos() =>
      _openTask(SosScreen(openServices: widget.services.reportingStorage.open));

  Widget _sosField(VoidCallback onPressed) => ListenableBuilder(
    listenable: widget.foundationStatusController,
    builder: (context, _) {
      final texts = context.texts;
      final status = widget.foundationStatusController.snapshot;
      return SosField(
        label: texts.sosTitle,
        action: texts.homeSos,
        note: status.sync == SyncActivity.blocked
            ? texts.sosNoteCannotSave
            : texts.sosNote,
        onPressed: onPressed,
      );
    },
  );

  /// The key is easy to touch by accident, so it only opens the large field.
  Future<void> _askForSos() async {
    final texts = context.texts;
    final isWanted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      // The second of two quick taps would close it again.
      isDismissible: false,
      sheetAnimationStyle: const AnimationStyle(
        duration: Duration(milliseconds: 150),
      ),
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(RescueSpace.edge),
            child: OutlinedButton(
              onPressed: () => Navigator.pop(context),
              child: Text(texts.sosNotNow),
            ),
          ),
          _sosField(() => Navigator.pop(context, true)),
        ],
      ),
    );
    if (mounted && (isWanted ?? false)) _openSos();
  }

  void _openReportFlow() => _openTask(
    ReportFlowScreen(
      openServices: widget.services.reportingStorage.open,
      onSos: _askForSos,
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
    );
  }
}

class _NavItem {
  const _NavItem(this.label, this.icon);

  final String label;
  final IconData icon;
}
