import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/core/identifiers/short_code.dart';
import 'package:rescue/core/position/position.dart';
import 'package:rescue/core/protocol/incident_payload.dart';
import 'package:rescue/core/protocol/receipt_state.dart';
import 'package:rescue/design_system/components/sos_key.dart';
import 'package:rescue/design_system/components/touch_pause.dart';
import 'package:rescue/features/incident_reporting/domain/entities/evidence_policy.dart';
import 'package:rescue/features/incident_reporting/domain/entities/incident_report_draft.dart';
import 'package:rescue/features/incident_reporting/domain/entities/saved_incident.dart';
import 'package:rescue/features/incident_reporting/domain/incident_reporting_services.dart';
import 'package:rescue/features/incident_reporting/presentation/pages/offline_confirmation_screen.dart';
import 'package:rescue/features/incident_reporting/presentation/pages/report_flow_screen.dart';
import 'package:rescue/features/position/position.dart';
import 'package:rescue/l10n/report_travel.dart';
import 'package:rescue/l10n/texts.dart';

import '../../../../support/evidence_fakes.dart';
import '../../../../support/fake_positions.dart';
import '../../../../support/sos_presses.dart';
import '../../../../support/tracking_fakes.dart';

void main() {
  late FakeDraftStore drafts;
  late FakeEvidenceRepository repository;
  late FakeCaptureSource capture;
  late DateTime now;
  late FakeIncidentTracking tracking;

  setUp(() {
    tracking = FakeIncidentTracking([]);
    drafts = FakeDraftStore();
    repository = FakeEvidenceRepository();
    capture = FakeCaptureSource();
    now = DateTime(2026, 8, 7, 14, 18);
  });

  /// Opens the report above another page, as the app does.
  Future<void> open(
    WidgetTester tester, {
    bool withEvidence = true,
    String? draftId,
    PositionTools? position,
    IncidentType? type,
  }) async {
    // Tall enough to build every row.
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: RescueLocalizations.localizationsDelegates,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => ReportFlowScreen(
                  sosKey: SosKey(testSosWords, onTap: () {}, onSos: () {}),
                  draftId: draftId,
                  type: type,
                  clock: () => now,
                  follow: followIn(tracking),
                  position: position ?? noPosition,
                  openServices: () async => IncidentReportingServices(
                    drafts: drafts,
                    evidence: withEvidence
                        ? EvidenceServices(
                            repository: repository,
                            capture: capture,
                          )
                        : null,
                  ),
                ),
              ),
            ),
            child: const Text('Start page'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Start page'));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
    await tester.pump(TouchPause.time);
  }

  Future<void> openReview(
    WidgetTester tester, {
    bool withEvidence = true,
  }) async {
    await open(tester, withEvidence: withEvidence);
    await tap(tester, 'Flood');
    await tap(tester, 'I do not know where');
  }

  testWidgets('three taps save a report without a single word', (tester) async {
    await open(tester);
    expect(find.text('What is happening?'), findsOneWidget);
    await tap(tester, 'Flood');
    expect(find.text('Where is it?'), findsOneWidget);
    await tap(tester, 'I do not know where');
    // What is missing is shown, and stops nobody.
    expect(find.text('Ready to save'), findsOneWidget);
    expect(find.text('Where is it?'), findsOneWidget);
    expect(find.text('How urgent is it?'), findsOneWidget);
    await tap(tester, 'Save report');

    expect(find.byType(OfflineConfirmationScreen), findsOneWidget);
    final report = drafts.completed.single;
    expect(report.type, IncidentType.flood);
    expect(report.place.words, isEmpty);
    expect(report.urgency, isNull);
    expect(report.peopleAffected, isNull);
    expect(report.hasInjuredOrTrapped, isNull);
    expect(report.hasAccessibilityNeeds, isNull);
    expect(report.hasImmediateHazard, isNull);
  });

  testWidgets('a kind that was chosen before begins with the place', (
    tester,
  ) async {
    await open(tester, type: IncidentType.fire);
    expect(find.text('Where is it?'), findsOneWidget);
    expect(find.text('I do not know where'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Behind the school');
    await tester.pump();
    expect(find.text('I do not know where'), findsNothing);
    await tap(tester, 'Continue');

    expect(find.text('Fire'), findsOneWidget);
    expect(find.text('Behind the school'), findsOneWidget);
    expect(find.text('Where is it?'), findsNothing);
  });

  group('the position', () {
    late FakePositionReader reader;
    setUp(() => reader = FakePositionReader());
    PositionTools tools({Position? pin}) =>
        positionTools(reader, pin: pin, clock: () => now);

    testWidgets('goes into the report with its accuracy and time', (
      tester,
    ) async {
      reader.last = [measured(age: const Duration(minutes: 4))];
      await open(tester, type: IncidentType.fire, position: tools());
      expect((reader.listeners, reader.questions), (0, 0));
      await tap(tester, 'Where I am, exactly');
      expect(
        find.text('Within about 18 m. 4 min ago (2:14\u00a0PM)'),
        findsOneWidget,
      );
      await tap(tester, 'Continue');
      expect(
        find.textContaining('Within about 18 m. 4 min ago (2:14\u00a0PM)'),
        findsOneWidget,
      );
      await tap(tester, 'Save report');
      final position = drafts.completed.single.place.position!;
      expect(position.accuracyMeters, 18);
      expect(position.capturedAt, now.subtract(const Duration(minutes: 4)));
      expect(reader.listeners, 0);
    });

    testWidgets('never stops somebody who wants to go on', (tester) async {
      await open(tester, type: IncidentType.fire, position: tools());
      await tap(tester, 'Where I am, exactly');
      expect(reader.listeners, 1);
      await tap(tester, 'Continue');
      expect(find.text('Ready to save'), findsOneWidget);

      // It still arrives while the person looks at the report.
      reader.find(measured(accuracy: 12));
      await tester.pumpAndSettle();
      await tap(tester, 'Save report');
      expect(drafts.completed.single.place.position!.accuracyMeters, 12);
      expect(reader.listeners, 0);
    });

    testWidgets('stays away when the person wants that', (tester) async {
      reader.last = [measured()];
      await open(tester, type: IncidentType.fire, position: tools());
      await tap(tester, 'Where I am, exactly');
      await tap(tester, 'No position');
      await tap(tester, 'Continue');
      await tap(tester, 'Save report');
      expect(
        drafts.completed.single.place,
        const ReportedPlace(isWithheld: true),
      );
    });

    testWidgets('can be a point on the map', (tester) async {
      final pin = pinAt(addis, at: now);
      await open(
        tester,
        type: IncidentType.fire,
        position: tools(pin: pin),
      );
      await tap(tester, 'A point on the map');
      await tap(tester, 'Continue');
      await tap(tester, 'Save report');
      expect(drafts.completed.single.place.position, pin);
    });

    testWidgets('of an unfinished report is still there', (tester) async {
      final pin = pinAt(addis, at: now);
      final draft = IncidentReportDraft(
        type: IncidentType.fire,
        place: ReportedPlace(words: 'At the gate', position: pin),
      );
      final again = IncidentReportDraft.fromJson(draft.toJson());
      expect(again.place, draft.place);
      drafts.saveDraft(again);
      await open(tester, draftId: draft.draftId, position: tools());
      expect(find.textContaining('At the gate'), findsOneWidget);
      expect(find.textContaining('Within about 20 m'), findsOneWidget);
      expect(reader.listeners, 0);
    });
  });

  testWidgets('the second of two quick taps does not save', (tester) async {
    await open(tester, type: IncidentType.fire);
    final button = tester.getCenter(find.text('I do not know where'));
    await tester.tapAt(button);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(button);
    await tester.pumpAndSettle();

    expect(find.text('Ready to save'), findsOneWidget);
    expect(drafts.completed, isEmpty);
  });

  testWidgets('going back shows the step before, and then leaves', (
    tester,
  ) async {
    await openReview(tester);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Where is it?'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('What is happening?'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Start page'), findsOneWidget);
    expect(drafts.draft!.type, IncidentType.flood);
  });

  testWidgets('"Finish later" leaves from every step and keeps the report', (
    tester,
  ) async {
    await openReview(tester);
    await tap(tester, 'Finish later');
    expect(find.text('Start page'), findsOneWidget);
    expect(drafts.draft!.type, IncidentType.flood);

    now = now.add(const Duration(minutes: 12));
    await tester.pumpWidget(const SizedBox());
    await open(tester, draftId: drafts.draft!.draftId);
    expect(find.textContaining('You began this report'), findsOneWidget);
    expect(find.textContaining('12 min ago'), findsOneWidget);
    await tap(tester, 'Use the time now');
    expect(find.textContaining('Just now'), findsOneWidget);
    expect(drafts.draft!.reportedAt.isAtSameMomentAs(now), isTrue);
    expect(find.text('Use the time now'), findsNothing);
  });

  testWidgets('"Finish later" keeps even a single sign, going back does not', (
    tester,
  ) async {
    await open(tester, type: IncidentType.fire);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Start page'), findsOneWidget);
    expect(drafts.unfinished, isEmpty);

    await tap(tester, 'Start page');
    await tap(tester, 'Finish later');
    expect(drafts.unfinished.single.type, IncidentType.fire);
  });

  testWidgets('one tap answers a question, and another takes it back', (
    tester,
  ) async {
    await openReview(tester);
    for (final (question, answer, says) in [
      ('How urgent is it?', 'High urgency', 'High urgency'),
      ('How many people need help?', '6 or more', '6 or more people need help'),
      ('Is somebody hurt or trapped?', 'Yes', 'Somebody is hurt or trapped'),
      ('Is the danger still there?', 'No', 'The danger is over'),
      ('Does somebody need extra help?', 'Yes', 'Somebody needs extra help'),
    ]) {
      await tap(tester, question);
      expect(find.text(question), findsOneWidget);
      await tap(tester, answer);
      expect(find.text('Ready to save'), findsOneWidget);
      expect(find.text(question), findsNothing);
      expect(find.text(says), findsOneWidget);
    }

    await tap(tester, 'The danger is over');
    await tap(tester, 'I do not know');
    expect(find.text('Is the danger still there?'), findsOneWidget);

    await tap(tester, 'What do you see?');
    await tester.enterText(find.byType(TextField), 'The water rises.');
    await tap(tester, 'Done');
    expect(find.text('The water rises.'), findsOneWidget);

    await tap(tester, 'Save report');
    final report = drafts.completed.single;
    expect(report.urgency, IncidentUrgency.high);
    expect(report.peopleAffected, 6);
    expect(report.isPeopleMinimum, isTrue);
    expect(report.hasInjuredOrTrapped, isTrue);
    expect(report.hasAccessibilityNeeds, isTrue);
    expect(report.hasImmediateHazard, isNull);
    expect(report.description, 'The water rises.');
  });

  testWidgets('the kind and who may read it can be changed', (tester) async {
    await openReview(tester);
    await tap(tester, 'Flood');
    expect(
      tester.getSemantics(find.text('Flood')),
      isSemantics(isButton: true, isSelected: true),
    );
    await tap(tester, 'Road crash');
    expect(find.text('Ready to save'), findsOneWidget);
    expect(find.text('Road crash'), findsOneWidget);

    await tap(tester, 'Only the people who help');
    await tap(tester, 'Also people whose phones carry it');
    expect(find.text('Also people whose phones carry it'), findsOneWidget);

    await tap(tester, 'Save report');
    expect(drafts.completed.single.type, IncidentType.road);
    expect(
      drafts.completed.single.visibilityPreference,
      IncidentVisibility.relayDevices,
    );
  });

  testWidgets('a report of an earlier version keeps every answer', (
    tester,
  ) async {
    final old = IncidentReportDraft.fromJson(const {
      'draftId': 'drf_old',
      'type': 'medical',
      'urgency': 'lifeThreatening',
      'placeDescription': 'Meskel Square',
      'peopleAffected': 12,
      'hasInjuredOrTrapped': true,
      'hasAccessibilityNeeds': false,
      'hasImmediateHazard': true,
      'reportedAt': '2026-08-07T10:00:00.000Z',
    });
    drafts.saveDraft(old);
    await open(tester, draftId: old.draftId);

    for (final answer in [
      'Injury or illness',
      'Meskel Square',
      'Life-threatening',
      '12 people need help',
      'Somebody is hurt or trapped',
      'The danger is still there',
      'Nobody needs extra help',
    ]) {
      expect(find.text(answer), findsOneWidget);
    }
  });

  group('photos and recordings', () {
    const question = 'Do you have photos or recordings?';

    testWidgets('are added, listed, and removed', (tester) async {
      await openReview(tester);
      await tap(tester, question);
      await tap(tester, 'Take a photo');
      expect(find.text('Added to this report (1 of 10)'), findsOneWidget);
      expect(find.textContaining('Photo, 2.0 MB'), findsOneWidget);

      await tap(tester, 'Done');
      expect(find.text('Photo, 2.0 MB'), findsOneWidget);

      await tap(tester, '1 photo, recording, or file');
      await tester.tap(find.byTooltip('Remove photo'));
      await tester.pumpAndSettle();
      await tap(tester, 'Keep');
      expect(repository.removed, isEmpty);

      await tester.tap(find.byTooltip('Remove photo'));
      await tester.pumpAndSettle();
      await tap(tester, 'Remove');
      expect(repository.removed, ['att_1']);
      expect(find.textContaining('Added to this report'), findsNothing);
    });

    testWidgets('a refused permission is explained and stops nothing', (
      tester,
    ) async {
      capture.failure = EvidenceFailureReason.permissionDenied;
      await openReview(tester);
      await tap(tester, question);
      await tap(tester, 'Record a voice note');

      expect(find.text('Evidence was not added'), findsOneWidget);
      await tap(tester, 'Done');
      expect(find.text('Save report'), findsOneWidget);
    });

    for (final (way, leave) in <(String, Future<void> Function(WidgetTester))>[
      ('the button', (tester) => tester.tap(find.text('Done'))),
      ('going back', (tester) => tester.binding.handlePopRoute()),
    ]) {
      testWidgets('leaving with $way keeps the voice note', (tester) async {
        await openReview(tester);
        await tap(tester, question);
        await tester.tap(find.text('Record a voice note'));
        await tester.pump();
        await tester.pump();
        expect(find.text('Recording voice note'), findsOneWidget);

        await leave(tester);
        await tester.pumpAndSettle();

        expect(capture.isRecording, isFalse);
        expect(repository.stored, hasLength(1));
      });
    }

    testWidgets('the background keeps the voice note', (tester) async {
      await openReview(tester);
      await tap(tester, question);
      await tester.tap(find.text('Record a voice note'));
      await tester.pump();
      await tester.pump();

      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump();
      for (final state in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();

      expect(repository.stored, hasLength(1));
    });

    testWidgets('a report is possible when they cannot be encrypted', (
      tester,
    ) async {
      await openReview(tester, withEvidence: false);
      await tap(tester, question);

      expect(find.text('Evidence is unavailable'), findsOneWidget);
      expect(find.text('Take a photo'), findsNothing);
      await tap(tester, 'Done');
      await tap(tester, 'Save report');
      expect(drafts.completed, hasLength(1));
    });
  });

  testWidgets('says when the saved report has to wait', (tester) async {
    for (final (wait, isSaid) in [
      (Duration.zero, false),
      (const Duration(seconds: 10), false),
      (const Duration(hours: 5), true),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: RescueLocalizations.localizationsDelegates,
          home: ReportTravelScope(
            travel: ReportTravel.forReal,
            child: OfflineConfirmationScreen(
              incident: SavedIncident(
                incidentId: 'inc_report',
                waitsFor: wait,
                isExercise: false,
              ),
              follow: followIn(tracking),
              sosKey: const SizedBox(),
            ),
          ),
        ),
      );
      expect(
        find.textContaining('5 reports in 24 hours. This one waits until'),
        isSaid ? findsOne : findsNothing,
      );
    }
  });

  testWidgets('confirms only after the report is saved', (tester) async {
    await openReview(tester);
    drafts.failWrites = true;

    await tap(tester, 'Save report');
    expect(find.byType(OfflineConfirmationScreen), findsNothing);
    expect(find.text('Not saved on this phone'), findsOneWidget);

    drafts.failWrites = false;
    await tap(tester, 'Save report');
    expect(find.byType(OfflineConfirmationScreen), findsOneWidget);
    expect(find.text(shortCodeFor('inc_report')), findsOneWidget);
    expect(find.text('Saved on this phone'), findsOneWidget);
    expect(find.text('Practice version'), findsOneWidget);
    expect(drafts.completed.single.type, IncidentType.flood);

    tracking.say(
      trackedSos(
        incidentId: 'inc_report',
        updates: [
          trackedUpdate(
            state: ReceiptState.relayed,
            receipts: [(ReceiptState.relayed, trackingNow)],
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1 phone nearby is carrying it'), findsOneWidget);
    expect(find.text('Saved on this phone'), findsNothing);
  });
}
