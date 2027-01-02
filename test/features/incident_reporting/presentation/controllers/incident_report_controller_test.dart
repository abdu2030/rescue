import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/protocol/incident_payload.dart';
import 'package:rescue/features/incident_reporting/domain/entities/incident_report_draft.dart';
import 'package:rescue/features/incident_reporting/presentation/controllers/incident_report_controller.dart';

import '../../../../support/evidence_fakes.dart';
import '../../../../support/fake_positions.dart';

void main() {
  test('leads from the kind over the place to the review, and back', () {
    final controller = IncidentReportController(
      autosaveStore: FakeDraftStore(),
      positions: noPosition.finder,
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
      positions: noPosition.finder,
      type: IncidentType.fire,
    );
    expect(chosen.step, ReportStep.place);
    expect(chosen.canGoBack, isFalse);
    expect(chosen.isRestored, isFalse);
    chosen.finishPlace();

    final restored = IncidentReportController(
      autosaveStore: store,
      positions: noPosition.finder,
      draftId: chosen.draft.draftId,
    );
    expect(restored.step, ReportStep.review);
    expect(restored.canGoBack, isFalse);
    expect(restored.isRestored, isTrue);
    expect(restored.draft.type, IncidentType.fire);
  });

  test('a new report begins beside an unfinished one', () async {
    final store = FakeDraftStore();
    final flood = IncidentReportController(
      autosaveStore: store,
      positions: noPosition.finder,
      type: IncidentType.flood,
    )..describePlace('Low crossing');

    final fire = IncidentReportController(
      autosaveStore: store,
      positions: noPosition.finder,
      type: IncidentType.fire,
    );
    expect(fire.isRestored, isFalse);
    expect(fire.step, ReportStep.place);
    expect(fire.draft.place.words, isEmpty);
    fire.finishPlace();
    expect(store.unfinished, [flood.draft, fire.draft]);

    await fire.submit();
    expect(store.completed.single.type, IncidentType.fire);
    expect(store.unfinished.single.place.words, 'Low crossing');
  });

  test('a sign that was pressed by mistake leaves nothing behind', () {
    final store = FakeDraftStore();
    IncidentReportController begin() => IncidentReportController(
      autosaveStore: store,
      positions: noPosition.finder,
      type: IncidentType.flood,
    );
    begin();
    IncidentReportController(autosaveStore: store, positions: noPosition.finder)
      ..selectType(IncidentType.fire)
      ..back()
      ..finishLater();
    expect(store.unfinished, hasLength(1), reason: 'the kind was chosen');

    begin().finishLater();
    expect(store.draft!.type, IncidentType.flood);
    begin().finishPlace();
    expect(store.unfinished, hasLength(3));
  });

  test('a kind that is changed on the way back is kept', () {
    final store = FakeDraftStore();
    IncidentReportController(autosaveStore: store, positions: noPosition.finder)
      ..selectType(IncidentType.flood)
      ..finishPlace()
      ..back()
      ..back()
      ..selectType(IncidentType.fire);
    expect(store.unfinished.single.type, IncidentType.fire);
  });

  test('leaving an unfinished report changes nothing', () {
    final store = FakeDraftStore()
      ..saveDraft(IncidentReportDraft(type: IncidentType.fire));
    final before = store.draft;
    IncidentReportController(
      autosaveStore: store,
      positions: noPosition.finder,
      draftId: before!.draftId,
    ).finishLater();
    expect(store.draft, same(before));
  });

  test('begins a new report when the unfinished one is gone', () {
    final controller = IncidentReportController(
      autosaveStore: FakeDraftStore(),
      positions: noPosition.finder,
      draftId: 'drf_gone',
    );
    expect(controller.isRestored, isFalse);
    expect(controller.step, ReportStep.kind);
    expect(controller.draft.draftId, isNot('drf_gone'));
  });

  test('queued draft state survives controller listener rebuilds', () {
    final controller = IncidentReportController(
      autosaveStore: FakeDraftStore(),
      positions: noPosition.finder,
      clock: () => DateTime.utc(2026, 8, 7, 10),
    );
    var changes = 0;
    controller.addListener(() => changes++);

    controller.describePlace('Near the bridge');
    controller.updatePeopleAffected(5);

    expect(changes, 2);
    expect(controller.draft.place.words, 'Near the bridge');
    expect(controller.draft.peopleAffected, 5);
  });

  test('autosaves and restores structured wizard fields', () {
    final store = FakeDraftStore();
    final first = IncidentReportController(
      autosaveStore: store,
      positions: noPosition.finder,
      clock: () => DateTime.utc(2026, 8, 7, 10),
    );

    first.updateDescription('Water is entering homes near the bridge.');
    first.updateUrgency(IncidentUrgency.high);
    first.updatePeopleAffected(7);
    first.updateAccessibilityNeeds(true);
    first.describePlace('Behind the school');
    first.updateVisibilityPreference(IncidentVisibility.relayDevices);

    final restored = IncidentReportController(
      autosaveStore: store,
      positions: noPosition.finder,
      draftId: first.draft.draftId,
      clock: () => DateTime.utc(2026, 8, 7, 11),
    );

    expect(restored.isRestored, isTrue);
    expect(
      restored.draft.description,
      'Water is entering homes near the bridge.',
    );
    expect(restored.draft.urgency, IncidentUrgency.high);
    expect(restored.draft.peopleAffected, 7);
    expect(restored.draft.hasAccessibilityNeeds, isTrue);
    expect(restored.draft.place.words, 'Behind the school');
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
      positions: noPosition.finder,
      clock: () => now,
    );

    now = DateTime.utc(2026, 8, 7, 10, 30);
    controller.refreshTimestamp();

    final restored = IncidentReportController(
      autosaveStore: store,
      positions: noPosition.finder,
      draftId: controller.draft.draftId,
      clock: () => DateTime.utc(2026, 8, 7, 11),
    );

    expect(restored.draft.reportedAt, DateTime.utc(2026, 8, 7, 10, 30));
  });

  test('keeps the draft id across edits and restarts', () {
    final store = FakeDraftStore();
    final first = IncidentReportController(
      autosaveStore: store,
      positions: noPosition.finder,
    );
    final id = first.draft.draftId;

    first.updateDescription('Smoke');

    expect(id, startsWith('drf_'));
    expect(first.draft.draftId, id);
    final restored = IncidentReportController(
      autosaveStore: store,
      positions: noPosition.finder,
      draftId: id,
    );
    expect(restored.draft.draftId, id);
    expect(restored.draft.description, 'Smoke');
  });

  test('shows a failed autosave until a later one succeeds', () async {
    final store = FakeDraftStore()..failWrites = true;
    final controller = IncidentReportController(
      autosaveStore: store,
      positions: noPosition.finder,
    );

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
    final controller = IncidentReportController(
      autosaveStore: store,
      positions: noPosition.finder,
    )..updateDescription('Smoke');

    expect(await controller.submit(), isNull);
    expect(controller.isUnsaved, isTrue);
    expect(store.draft?.description, 'Smoke');

    store.failWrites = false;
    expect((await controller.submit())?.incidentId, 'inc_report');
    expect(store.completed.single.description, 'Smoke');
  });
}
