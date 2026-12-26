import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/features/incident_reporting/presentation/controllers/incident_report_controller.dart';

import '../../../../support/evidence_fakes.dart';

void main() {
  test('selecting an incident type advances to location step', () {
    final controller = IncidentReportController(
      autosaveStore: FakeDraftStore(),
      clock: () => DateTime.utc(2026, 8, 7, 10),
    );

    controller.selectType('Flood');

    expect(controller.step, 1);
    expect(controller.draft.type, 'Flood');
  });

  test('queued draft state survives controller listener rebuilds', () {
    final controller = IncidentReportController(
      autosaveStore: FakeDraftStore(),
      clock: () => DateTime.utc(2026, 8, 7, 10),
    );
    var changes = 0;
    controller.addListener(() => changes++);

    controller.updateLocationMode('Share approximate location');
    controller.updatePeopleAffected(5);

    expect(changes, 2);
    expect(controller.draft.locationMode, 'Share approximate location');
    expect(controller.draft.peopleAffected, 5);
  });

  test('autosaves and restores structured wizard fields', () {
    final store = FakeDraftStore();
    final first = IncidentReportController(
      autosaveStore: store,
      clock: () => DateTime.utc(2026, 8, 7, 10),
    );

    first.updateDescription('Water is entering homes near the bridge.');
    first.updateUrgency('High urgency');
    first.updatePeopleAffected(7);
    first.updateAccessibilityNeeds(true);
    first.updateLocationSource('Reporter description');
    first.updateLocationAccuracy(250);
    first.updateVisibilityPreference('Share with nearby relay devices');

    final restored = IncidentReportController(
      autosaveStore: store,
      clock: () => DateTime.utc(2026, 8, 7, 11),
    );

    expect(restored.hasAutosavedDraft, isTrue);
    expect(
      restored.draft.description,
      'Water is entering homes near the bridge.',
    );
    expect(restored.draft.urgency, 'High urgency');
    expect(restored.draft.peopleAffected, 7);
    expect(restored.draft.hasAccessibilityNeeds, isTrue);
    expect(restored.draft.locationSource, 'Reporter description');
    expect(restored.draft.locationAccuracyMeters, 250);
    expect(
      restored.draft.visibilityPreference,
      'Share with nearby relay devices',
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

    expect(await controller.submit(), isFalse);
    expect(controller.isUnsaved, isTrue);
    expect(store.draft?.description, 'Smoke');

    store.failWrites = false;
    expect(await controller.submit(), isTrue);
    expect(store.completed.single.description, 'Smoke');
  });
}
