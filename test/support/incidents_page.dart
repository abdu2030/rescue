import 'package:material_ui/material_ui.dart';
import 'package:rescue/core/position/map_point.dart';
import 'package:rescue/core/position/position.dart';
import 'package:rescue/features/shared_incidents/shared_incidents.dart';
import 'package:rescue/features/synchronisation/synchronisation.dart';

import 'account_page.dart';
import 'fake_sync.dart';

/// The emergencies that members share, with the real rules and storage, and a
/// pretended server and clock.
class IncidentsOnPhone {
  IncidentsOnPhone._(this.phone) : storage = SyncStockOnPhone(() => phone.now);

  /// Abeba is signed in, at noon, as the pictures show it, unless [now] says
  /// something else.
  static Future<IncidentsOnPhone> open({
    String role = 'responder',
    List<String> regions = const [],
    DateTime? now,
  }) async {
    await _last?.close();
    final phone = AccountOnPhone(start: now ?? DateTime(2026, 8, 5, 12));
    phone.server
      ..roles = {'org_fire': role}
      ..regions = regions;
    await phone.signIn();
    final page = _last = IncidentsOnPhone._(phone);
    page.controller = IncidentsController(
      account: await phone.keeper(),
      openStock: () async => page.storage.stock,
      clock: () => phone.now,
    );
    return page;
  }

  /// A test may look at several phones, one after the other.
  static IncidentsOnPhone? _last;

  static const me = SyncStockOnPhone.accountId;

  final AccountOnPhone phone;
  final SyncStockOnPhone storage;
  late final IncidentsController controller;
  String? _cursor;
  int _count = 0;

  /// What the server passes on next.
  Future<void> fetch(
    List<SyncChange> changes, {
    String organisationId = 'org_fire',
    bool startsAgain = false,
  }) async {
    final cursor = 'cursor ${++_count}';
    await storage.stock.keepPage(
      syncPage(cursor, changes: changes, startsAgain: startsAgain),
      accountId: me,
      organisationId: organisationId,
      after: _cursor,
    );
    _cursor = cursor;
    await controller.refresh();
  }

  /// The list, from which every page opens as in the app.
  Widget list() => Builder(
    builder: (context) => IncidentsScreen(
      controller: controller,
      onIncident: (incident) => _push(context, page()),
    ),
  );

  Widget page() => Builder(
    builder: (context) => IncidentPage(
      controller: controller,
      organisationId: 'org_fire',
      incidentId: testIncident,
      onOpen: (page) => _push(context, page),
      onUpdates: () => updatesOpened++,
      choosePoint: (start) async {
        askedFrom.add(start);
        return chosenPoint;
      },
      onMap: () => shownOnMap++,
    ),
  );

  int updatesOpened = 0;

  /// What the person chooses on the map. Null when they go back.
  Position? chosenPoint;

  /// Where the map began each time.
  final askedFrom = <MapPoint?>[];
  int shownOnMap = 0;

  static void _push(BuildContext context, Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  SharedIncident? get incident => controller.incident('org_fire', testIncident);

  Future<void> close() async {
    if (_last != this) return;
    _last = null;
    controller.dispose();
    await storage.database.close();
  }
}
