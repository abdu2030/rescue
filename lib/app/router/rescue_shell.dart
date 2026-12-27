import 'package:material_ui/material_ui.dart';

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

  List<_NavItem> get _items => switch (_role) {
    UserRole.guest => const [
      _NavItem('Home', Icons.home_outlined),
      _NavItem('Report', Icons.emergency_outlined),
      _NavItem('Safety', Icons.health_and_safety_outlined),
    ],
    UserRole.responder => const [
      _NavItem('Assignments', Icons.assignment_outlined),
      _NavItem('Map', Icons.map_outlined),
      _NavItem('Alerts', Icons.warning_amber_outlined),
      _NavItem('Mesh', Icons.hub_outlined),
      _NavItem('More', Icons.menu_outlined),
    ],
    UserRole.coordinator => const [
      _NavItem('Field map', Icons.map_outlined),
      _NavItem('Incidents', Icons.list_alt_outlined),
      _NavItem('Teams', Icons.groups_outlined),
      _NavItem('Alerts', Icons.warning_amber_outlined),
      _NavItem('More', Icons.menu_outlined),
    ],
    _ => const [
      _NavItem('Home', Icons.home_outlined),
      _NavItem('Map', Icons.map_outlined),
      _NavItem('Reports', Icons.fact_check_outlined),
      _NavItem('Alerts', Icons.warning_amber_outlined),
      _NavItem('More', Icons.menu_outlined),
    ],
  };

  @override
  Widget build(BuildContext context) {
    final selected = _index.clamp(0, _items.length - 1);
    return Scaffold(
      appBar: AppBar(
        title: Text(_items[selected].label),
        actions: [
          IconButton(
            tooltip: 'Secure unlock',
            icon: const Icon(Icons.lock_outline),
            onPressed: () =>
                _open(SecureUnlockScreen(showsExamples: widget.showsExamples)),
          ),
          if (widget.showsExamples)
            IconButton(
              tooltip: 'Change role',
              icon: const Icon(Icons.switch_account_outlined),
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
          for (final item in _items)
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
    Scaffold(
      appBar: AppBar(title: const Text('My reports')),
      body: _reports(),
    ),
  );

  void _showRoleSheet() {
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
                  'View as',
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
                        title: Text(role.label),
                        subtitle: Text(role.note),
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
