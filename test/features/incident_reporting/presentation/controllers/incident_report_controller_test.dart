import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/protocol/incident_payload.dart';
import 'package:rescue/features/incident_reporting/presentation/controllers/incident_report_controller.dart';

import '../../../../support/evidence_fakes.dart';

void main() {
  test('leads from the kind over the place to the review, and back', () {
    final controller = IncidentReportController(
      autosaveStore: FakeDraftStore(),
    );
    expect(controller.canGoBack, isFalse);

    controller.selectType(IncidentType.flood);
    expect(controller.step, ReportStep.place);
    expect(controller.draft.type, IncidentType.flood);
    controller.finishPlace();
    expect(controller.step, ReportStep.review);

    // Changing the kind from the review does not ask for the place again.
    controller.selectType(IncidentType.fire);
    expect(controller.step, ReportStep.review);

    controller
      ..back()
      ..back();
    expect(controller.step, ReportStep.kind);
    expect(controller.canGoBack, isFalse);
  });

  test('begins where the person is needed', () {
    final store = FakeDraftStore();
    final chosen = IncidentReportController(
      autosaveStore: store,
      type: IncidentType.fire,
    );
    expect(chosen.step, ReportStep.place);
    expect(chosen.canGoBack, isFalse);
    expect(chosen.isRestored, isFalse);

    // Another kind must not change what the person began.
    final restored = IncidentReportController(
      autosaveStore: store,
      type: IncidentType.flood,
    );
    expect(restored.step, ReportStep.review);
    expect(restored.canGoBack, isFalse);
    expect(restored.isRestored, isTrue);
    expect(restored.draft.type, IncidentType.fire);
  });

  test('queued draft state survives controller listener rebuilds', () {
    final controller = IncidentReportController(
      autosaveStore: FakeDraftStore(),
      clock: () => DateTime.utc(2026, 8, 7, 10),
    );
    var changes = 0;
    controller.addListener(() => changes++);

    controller.updatePlaceDescription('Near the bridge');
    controller.updatePeopleAffected(5);

    expect(changes, 2);
    expect(controller.draft.placeDescription, 'Near the bridge');
    expect(controller.draft.peopleAffected, 5);
  });

  test('autosaves and restores structured wizard fields', () {
    final store = FakeDraftStore();
    final first = IncidentReportController(
      autosaveStore: store,
      clock: () => DateTime.utc(2026, 8, 7, 10),
    );

    first.updateDescription('Water is entering homes near the bridge.');
    first.updateUrgency(IncidentUrgency.high);
    first.updatePeopleAffected(7);
    first.updateAccessibilityNeeds(true);
    first.updatePlaceDescription('Behind the school');
    first.updateVisibilityPreference(IncidentVisibility.relayDevices);

    final restored = IncidentReportController(
      autosaveStore: store,
      clock: () => DateTime.utc(2026, 8, 7, 11),
    );

    expect(restored.hasAutosavedDraft, isTrue);
    expect(
      restored.draft.description,
      'Water is entering homes near the bridge.',
    );
    expect(restored.draft.urgency, IncidentUrgency.high);
    expect(restored.draft.peopleAffected, 7);
    expect(restored.draft.hasAccessibilityNeeds, isTrue);
    expect(restored.draft.placeDescription, 'Behind the school');
    expect(
      restored.draft.visibilityPreference,
      IncidentVisibility.relayDevices,
    );
  });

  test('refreshes timestamp through the autosaved draft', () {
    var now = DateTime.utc(2026, 8, 7, 10);
    final store = FakeDraftStore();
    final controller = IncidentReportController(
      autosaveStore: store,
      clock: () => now,
    );

    now = DateTime.utc(2026, 8, 7, 10, 30);
    controller.refreshTimestamp();

    final restored = IncidentReportController(
      autosaveStore: store,
      clock: () => DateTime.utc(2026, 8, 7, 11),
    );

    expect(restored.draft.reportedAt, DateTime.utc(2026, 8, 7, 10, 30));
  });

  test('keeps the draft id across edits and restarts', () {
    final store = FakeDraftStore();
    final first = IncidentReportController(autosaveStore: store);
    final id = first.draft.draftId;

    first.updateDescription('Smoke');

    expect(id, startsWith('drf_'));
    expect(first.draft.draftId, id);
    expect(IncidentReportController(autosaveStore: store).draft.draftId, id);
  });

  test('shows a failed autosave until a later one succeeds', () async {
    final store = FakeDraftStore()..failWrites = true;
    final controller = IncidentReportController(autosaveStore: store);

    controller.updateDescription('Smoke');
    await pumpEventQueue();
    expect(controller.isUnsaved, isTrue);

    store.failWrites = false;
    controller.updateDescription('Smoke on floor 3');
    await pumpEventQueue();
    expect(controller.isUnsaved, isFalse);
  });

  test('submitting reports whether the report was saved', () async {
    final store = FakeDraftStore()..failWrites = true;
    final controller = IncidentReportController(autosaveStore: store)
      ..updateDescription('Smoke');

    expect(await controller.submit(), isNull);
    expect(controller.isUnsaved, isTrue);
    expect(store.draft?.description, 'Smoke');

    store.failWrites = false;
    expect((await controller.submit())?.incidentId, 'inc_report');
    expect(store.completed.single.description, 'Smoke');
  });
}
