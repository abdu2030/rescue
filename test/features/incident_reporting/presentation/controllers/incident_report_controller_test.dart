import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/features/incident_reporting/presentation/controllers/file_incident_draft_autosave_store.dart';
import 'package:rescue/features/incident_reporting/presentation/controllers/incident_report_controller.dart';

void main() {
  test('selecting an incident type advances to location step', () {
    final controller = IncidentReportController(
      autosaveStore: MemoryIncidentDraftAutosaveStore(),
      clock: () => DateTime.utc(2026, 8, 7, 10),
    );

    controller.selectType('Flood');

    expect(controller.step, 1);
    expect(controller.draft.type, 'Flood');
  });

  test('queued draft state survives controller listener rebuilds', () {
    final controller = IncidentReportController(
      autosaveStore: MemoryIncidentDraftAutosaveStore(),
      clock: () => DateTime.utc(2026, 8, 7, 10),
    );
    var changes = 0;
    controller.addListener(() => changes++);

    controller.updateLocationMode('Share approximate location');
    controller.updatePeopleAffected(5);
    controller.updateVoiceNote(false);
    controller.updatePhoto(true);

    expect(changes, 4);
    expect(controller.draft.locationMode, 'Share approximate location');
    expect(controller.draft.peopleAffected, 5);
    expect(controller.draft.attachmentLabels, ['Photo, 1.8 MB']);
  });

  test('autosaves and restores structured wizard fields', () {
    final store = MemoryIncidentDraftAutosaveStore();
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
    final store = MemoryIncidentDraftAutosaveStore();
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

  test('file autosave store restores a draft after reopening', () async {
    final fileName =
        'incident-draft-${DateTime.now().microsecondsSinceEpoch}.json';
    final store = await FileIncidentDraftAutosaveStore.open(fileName: fileName);
    addTearDown(store.clearDraft);

    final first = IncidentReportController(
      autosaveStore: store,
      clock: () => DateTime.utc(2026, 8, 7, 10),
    );
    first.updateDescription('Smoke visible from the third floor.');
    first.updateLocationSource('Manual map pin');
    first.updateLocationAccuracy(40);

    final reopened = await FileIncidentDraftAutosaveStore.open(
      fileName: fileName,
    );
    addTearDown(reopened.clearDraft);
    final restored = IncidentReportController(
      autosaveStore: reopened,
      clock: () => DateTime.utc(2026, 8, 7, 11),
    );

    expect(restored.draft.description, 'Smoke visible from the third floor.');
    expect(restored.draft.locationSource, 'Manual map pin');
    expect(restored.draft.locationAccuracyMeters, 40);
  });
}
