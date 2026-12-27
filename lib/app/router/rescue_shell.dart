import 'package:material_ui/material_ui.dart';

import '../../design_system/components/rescue_app_bar.dart';
import '../../design_system/tokens/rescue_icons.dart';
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
  UserRole _role = UserRole.guest;
  int _index = 0;

  List<_NavItem> _items(RescueLocalizations texts) => switch (_role) {
    UserRole.guest => [
      _NavItem(texts.navHome, RescueIcons.home),
      _NavItem(texts.navReport, RescueIcons.emergency),
      _NavItem(texts.navSafety, RescueIcons.safety),
    ],
    UserRole.responder => [
      _NavItem(texts.navAssignments, RescueIcons.task),
      _NavItem(texts.navMap, RescueIcons.map),
      _NavItem(texts.navAlerts, RescueIcons.warning),
      _NavItem(texts.navMesh, RescueIcons.network),
      _NavItem(texts.navMore, RescueIcons.menu),
    ],
    UserRole.coordinator => [
      _NavItem(texts.navFieldMap, RescueIcons.map),
      _NavItem(texts.navIncidents, RescueIcons.list),
      _NavItem(texts.navTeams, RescueIcons.people),
      _NavItem(texts.navAlerts, RescueIcons.warning),
      _NavItem(texts.navMore, RescueIcons.menu),
    ],
    _ => [
      _NavItem(texts.navHome, RescueIcons.home),
      _NavItem(texts.navMap, RescueIcons.map),
      _NavItem(texts.navReports, RescueIcons.reports),
      _NavItem(texts.navAlerts, RescueIcons.warning),
      _NavItem(texts.navMore, RescueIcons.menu),
    ],
  };

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final items = _items(texts);
    final selected = _index.clamp(0, items.length - 1);
    return Scaffold(
      appBar: RescueAppBar(
        items[selected].label,
        actions: [
          IconButton(
            tooltip: texts.unlockTitle,
            icon: const Icon(RescueIcons.lock),
            onPressed: () =>
                _open(SecureUnlockScreen(showsExamples: widget.showsExamples)),
          ),
          if (widget.showsExamples)
            IconButton(
              tooltip: texts.roleChange,
              icon: const Icon(RescueIcons.changeRole),
              onPressed: _showRoleSheet,
            ),
        ],
      ),
      body: Column(
        children: [
          FoundationStatusBar(
            controller: widget.foundationStatusController,
            onTap: _openReadiness,
          ),
          Expanded(
            child: IndexedStack(index: selected, children: _screens()),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selected,
        onDestinationSelected: (value) => setState(() => _index = value),
        destinations: [
          for (final item in items)
            NavigationDestination(
              tooltip: item.label,
              icon: Icon(item.icon),
              label: item.label,
            ),
        ],
      ),
    );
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
      _more(),
    ],
    UserRole.coordinator => [
      const CoordinatorMapScreen(),
      const CoordinatorIncidentsScreen(),
      const TeamsScreen(),
      const AlertsScreen(),
      _more(),
    ],
    _ => [
      _home(),
      const MapScreen(showTeams: false),
      _reports(),
      const AlertsScreen(),
      _more(),
    ],
  };

  Widget _more() => MoreScreen(
    isGuest: _role == UserRole.guest,
    onTheme: widget.onThemeChanged,
    onReadiness: _openReadiness,
    open: _open,
  );

  Widget _home() => EmergencyHomeScreen(
    showsExamples: widget.showsExamples,
    onSos: _openSos,
    onReport: _openReportFlow,
    onMyReports: _openMyReports,
    onReadiness: _openReadiness,
  );

  Widget _reports() => ReportsScreen(
    openTracking: widget.services.openTracking,
    onContinueReport: _openReportFlow,
  );

  Future<void> _open(Widget screen) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => screen));
    // The number of waiting reports may have changed.
    if (mounted) await widget.phoneStatus.refresh();
  }

  void _openReadiness() => _open(
    ReadinessScreen(
      controller: widget.phoneStatus,
      onMyReports: _openMyReports,
    ),
  );

  void _openSos() =>
      _open(SosScreen(openServices: widget.services.reportingStorage.open));

  void _openReportFlow() => _open(
    ReportFlowScreen(openServices: widget.services.reportingStorage.open),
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
