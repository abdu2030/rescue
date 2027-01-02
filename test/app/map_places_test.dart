import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/app/app.dart';
import 'package:rescue/app/map_places.dart';
import 'package:rescue/core/position/map_point.dart';
import 'package:rescue/features/offline_maps/offline_maps.dart';
import 'package:rescue/features/public_records/public_records.dart';
import 'package:rescue/features/shared_incidents/shared_incidents.dart';
import 'package:rescue/features/synchronisation/synchronisation.dart';

import '../support/fake_positions.dart';
import '../support/fake_sync.dart';
import '../support/guest_app.dart';
import '../support/guest_walk.dart';
import '../support/incidents_page.dart';
import '../support/map_on_screen.dart';

/// Who may see what on the map.
void main() {
  const position = IncidentQuestion.position;
  final gate = pinAt(MapPoint(8.995, 38.79), accuracyMeters: 20);
  final bridge = pinAt(gate.point.moved(900, 0), accuracyMeters: 50);
  late IncidentsOnPhone member;

  Future<void> open(List<SyncChange> changes) async {
    // The app around it has the clock of this computer.
    member = await IncidentsOnPhone.open(
      role: 'coordinator',
      now: DateTime.now(),
    );
    addTearDown(member.close);
    await member.fetch(changes);
  }

  Future<List<SyncChange>> twoPins() async => [
    await said(
      'acc_dawit',
      '1',
      answers: {
        position: IncidentAnswer(gate.toJson()),
        IncidentQuestion.incidentType: const IncidentAnswer('flood'),
      },
    ),
    await said(
      'acc_sara',
      '2',
      answers: {position: IncidentAnswer(bridge.toJson())},
    ),
    await assigned('acc_dawit', content: {'incidentId': testIncident}),
  ];

  test('a member sees each pin, and how many people were sent', () async {
    await open(await twoPins());
    final account = await member.phone.open();
    addTearDown(account.dispose);
    KnownPlaces known() => placesToShow(
      records: null,
      incidents: member.controller,
      account: account,
      examples: const [],
    );
    expect(known().isLocked, isTrue);
    expect(known().places, isEmpty);

    await account.unlock(reason: 'reason');
    final places = known().places;
    expect(known().isLocked, isFalse);
    expect([
      for (final it in places) it.point,
    ], unorderedEquals([gate.point, bridge.point]));
    for (final it in places) {
      expect(it.kind, PlaceKind.emergency);
      expect(it.isDisputed, isTrue);
      expect(it.sentPeople, 1);
      expect(it.incidentType, 'flood');
      expect(it.emergency!.incidentId, testIncident);
    }
    expect({for (final it in places) it.id}, hasLength(2));

    member.phone.lock.lock();
    expect(known().places, isEmpty);
  });

  test('nobody sees a pin without an account', () async {
    await open(await twoPins());
    final places = placesToShow(
      records: null,
      incidents: member.controller,
      account: null,
      examples: const [],
    );
    expect(places.places, isEmpty);
    expect((places.isLocked, places.canReceive), (false, false));
  });

  testWidgets('in the app, an emergency is on the map until the lock', (
    tester,
  ) async {
    usePhone(tester);
    await open(await twoPins());
    await tester.pumpWidget(
      RescueMeshApp(
        key: UniqueKey(),
        services: guestServices(
          hasSos: false,
          records: recordsOf(
            PublicRecords(
              places: [testPlace(confirmedAt: DateTime.now())],
              fetchedAt: DateTime.now(),
            ),
          ),
          account: (
            keeper: await member.phone.keeper(),
            lock: member.phone.lock,
          ),
          sync: (
            server: FakeSyncServer(),
            openStock: () async => member.storage.stock,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Map').last);
    await tester.pumpAndSettle();
    expect(find.text('Meskel Square shelter'), findsOneWidget);
    expect(find.textContaining('Flood'), findsNothing);

    Future<void> tap(Finder button) async {
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    await tap(find.text('Unlock to see emergencies'));
    await tap(find.text('Unlock'));
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.textContaining('Flood, '), findsNWidgets(2));

    await tap(find.textContaining('Flood, ').first);
    await tap(find.text('Open this emergency'));
    expect(find.byType(IncidentPage), findsOneWidget);
    await tap(find.text('Show on the map'));
    expect(find.byType(IncidentPage), findsNothing);
    expect(find.byType(MapScreen), findsOneWidget);

    // The phone lay on the table for a while.
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    member.phone.now = member.phone.now.add(const Duration(minutes: 5));
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(find.textContaining('Flood, '), findsNothing);
    expect(find.text('Unlock to see emergencies'), findsOneWidget);
  });
}
