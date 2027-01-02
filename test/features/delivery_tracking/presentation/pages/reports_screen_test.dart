import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/app/theme/rescue_theme.dart';
import 'package:rescue/core/position/position.dart';
import 'package:rescue/core/protocol/incident_payload.dart';
import 'package:rescue/core/protocol/receipt_state.dart';
import 'package:rescue/design_system/components/form_tiles.dart';
import 'package:rescue/features/delivery_tracking/delivery_tracking.dart';
import 'package:rescue/features/delivery_tracking/presentation/pages/correction_page.dart';
import 'package:rescue/features/position/position.dart';
import 'package:rescue/l10n/report_travel.dart';
import 'package:rescue/l10n/texts.dart';

import '../../../../support/fake_positions.dart';
import '../../../../support/tracking_fakes.dart';

void main() {
  late FakeIncidentTracking tracking;
  late List<String> continued;

  Future<void> openList(
    WidgetTester tester, {
    Future<IncidentTracking> Function()? openTracking,
    ReportTravel travel = ReportTravel.staysHere,
    PositionTools? position,
  }) async {
    continued = [];
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        localizationsDelegates: RescueLocalizations.localizationsDelegates,
        theme: RescueTheme.light(),
        builder: (context, child) =>
            ReportTravelScope(travel: travel, child: child!),
        home: Scaffold(
          body: ReportsScreen(
            openTracking: openTracking ?? () async => tracking,
            onContinueReport: continued.add,
            position: position ?? noPosition,
            clock: () => trackingNow,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openReport(
    WidgetTester tester, {
    PositionTools? position,
  }) async {
    await openList(tester, position: position);
    await tester.tap(find.textContaining(trackedSos().shortCode));
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  TrackedIncident relayedSos() => trackedSos(
    canBeRemoved: false,
    updates: [
      trackedUpdate(
        state: ReceiptState.relayed,
        receipts: [
          (ReceiptState.relayed, trackingNow),
          (ReceiptState.relayed, trackingNow),
        ],
      ),
    ],
  );

  testWidgets('says what this version can do with a report', (tester) async {
    for (final travel in ReportTravel.values) {
      tracking = FakeIncidentTracking([trackedSos()]);
      await openList(tester, travel: travel);
      final stays = find.textContaining('cannot pass reports on');
      final travels = find.textContaining('with RescueMesh can carry');
      final online = find.textContaining('over the internet');
      expect(stays, travel.works ? findsNothing : findsOne);
      expect(travels, travel.works ? findsOne : findsNothing);
      expect(online, travel.usesInternet ? findsOne : findsNothing);
      expect(find.textContaining('official emergency number'), findsOne);

      await tester.tap(find.textContaining(trackedSos().shortCode));
      await tester.pumpAndSettle();
      expect(stays, travel.works ? findsNothing : findsOne);
      expect(travels, travel.works ? findsOne : findsNothing);
      expect(online, travel.usesInternet ? findsOne : findsNothing);
    }
  });

  testWidgets('says until when a report waits for its turn', (tester) async {
    final later = trackingNow.add(const Duration(hours: 2));
    final carried = trackedUpdate(
      state: ReceiptState.relayed,
      receipts: [(ReceiptState.relayed, trackingNow)],
    );
    for (final (report, travel, isSaid) in [
      (waitingReport(waitsUntil: later), ReportTravel.forReal, true),
      (waitingReport(waitsUntil: later), ReportTravel.staysHere, false),
      (waitingReport(waitsUntil: trackingNow), ReportTravel.forReal, false),
      (
        waitingReport(waitsUntil: later, updates: [carried]),
        ReportTravel.forReal,
        false,
      ),
      (trackedSos(), ReportTravel.forReal, false),
    ]) {
      tracking = FakeIncidentTracking([report]);
      await openList(tester, travel: travel);
      await tester.tap(find.textContaining(report.shortCode));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('5 reports in 24 hours. This one waits until'),
        isSaid ? findsOne : findsNothing,
      );
    }
  });

  testWidgets('says so when there is nothing yet', (tester) async {
    tracking = FakeIncidentTracking([]);
    await openList(tester);

    expect(
      find.text('SOS and reports that you save appear here.'),
      findsOneWidget,
    );
  });

  testWidgets('says that reports may be missing after damage', (tester) async {
    tracking = FakeIncidentTracking([])..damagedAt = trackingNow;
    await openList(tester);

    expect(find.text('Older reports may be missing'), findsOneWidget);
    expect(find.textContaining('save it again'), findsOneWidget);
  });

  testWidgets('lists reports, follows changes, and continues a draft', (
    tester,
  ) async {
    tracking = FakeIncidentTracking(
      [trackedSos()],
      unfinished: [
        for (final type in ['fire', 'flood'])
          UnfinishedReport(
            draftId: 'drf_$type',
            typeCode: type,
            changedAt: trackingNow,
          ),
      ],
    );
    await openList(tester);

    expect(find.text('1 report is only on this phone'), findsOneWidget);
    expect(find.text('Saved on this phone'), findsOneWidget);
    // Two that look the same would be a guess.
    expect(find.text('Unfinished report'), findsNWidgets(2));
    await tester.tap(find.text('Flood'));
    expect(continued, ['drf_flood']);

    tracking.incidents = [relayedSos()];
    tracking.announce();
    await tester.pumpAndSettle();
    expect(find.text('2 phones nearby are carrying it'), findsOneWidget);
    expect(find.text('1 report is only on this phone'), findsNothing);
  });

  testWidgets('does not show an empty list when reading failed', (
    tester,
  ) async {
    tracking = FakeIncidentTracking([trackedSos()]);
    var isBroken = true;
    await openList(
      tester,
      openTracking: () async =>
          isBroken ? throw StateError('locked') : tracking,
    );
    expect(find.text('Your reports cannot be read right now'), findsOneWidget);
    expect(
      find.text('SOS and reports that you save appear here.'),
      findsNothing,
    );

    isBroken = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.textContaining(trackedSos().shortCode), findsOneWidget);
    expect(find.text('Your reports cannot be read right now'), findsNothing);
  });

  testWidgets('a relayed report never looks confirmed', (tester) async {
    tracking = FakeIncidentTracking([relayedSos()]);
    await openReport(tester);

    expect(find.text('2 phones nearby are carrying it'), findsOneWidget);
    // The line shows two phones, and three steps that have not happened.
    expect(find.text('2 phones nearby'), findsOneWidget);
    expect(find.text('Carrying it for you'), findsOneWidget);
    expect(find.text('Coordination centre'), findsOneWidget);
    expect(find.text('Not yet'), findsNWidgets(3));
    for (final claim in ['Has received it', 'Has seen it']) {
      expect(find.text(claim), findsNothing);
    }
    expect(find.textContaining('does not mean that help'), findsOneWidget);
    for (final claim in ['Sent', 'Delivered', 'Received']) {
      expect(find.textContaining(claim), findsNothing);
    }
  });

  testWidgets('says for each file what is proven about it', (tester) async {
    ProvenWay way(ReceiptState state, [int phones = 0]) => trackedUpdate(
      state: state,
      receipts: List.filled(phones, (ReceiptState.relayed, trackingNow)),
    );
    TrackedIncident report(ReceiptState state) => TrackedIncident(
      incidentId: 'inc_sos',
      isSos: false,
      isExercise: true,
      details: const IncidentDetails(typeCode: 'flood'),
      updates: [
        trackedUpdate(state: state),
        if (state == ReceiptState.cancelled)
          trackedUpdate(kind: IncidentUpdateKind.cancelled),
      ],
      files: [
        TrackedFile(
          kind: 'photo',
          bytes: 2048,
          way: way(ReceiptState.relayed, 3),
        ),
        TrackedFile(
          kind: 'video',
          bytes: 20 * 1024 * 1024,
          way: way(ReceiptState.queued),
        ),
        const TrackedFile(kind: 'voiceNote', bytes: 100),
      ],
      canBeRemoved: false,
    );
    List<String> rows() => [
      for (final row in tester.widgetList<ReviewRow>(
        find.byType(ReviewRow, skipOffstage: false),
      ))
        if (row.label.contains(RegExp('Photo|Video|Voice')))
          '${row.label}: ${row.value}',
    ];
    final note = find.textContaining(
      'A phone counts once it has the whole file',
      skipOffstage: false,
    );

    tracking = FakeIncidentTracking([report(ReceiptState.received)]);
    await openList(tester, travel: ReportTravel.forReal);
    await tester.tap(find.textContaining(trackedSos().shortCode));
    await tester.pumpAndSettle();
    // The centre has the text, which says nothing about the files.
    expect(rows(), [
      'Photo, 2 KB: 3 phones nearby are carrying it',
      'Video, 20.0 MB: Saved on this phone',
      'Voice note, 100 B: Saved on this phone',
    ]);
    expect(note, findsOne);

    tracking.incidents = [report(ReceiptState.cancelled)];
    tracking.announce();
    await tester.pumpAndSettle();
    expect(rows(), everyElement(endsWith(': Cancelled by you')));
    expect(note, findsNothing);
  });

  testWidgets('deletes a report that only this phone has', (tester) async {
    tracking = FakeIncidentTracking([trackedSos()]);
    await openReport(tester);
    await tapText(tester, 'Cancel this SOS');
    await tapText(tester, 'Keep it');
    expect(tracking.incidents, hasLength(1));

    await tapText(tester, 'Cancel this SOS');
    await tapText(tester, 'Delete');
    expect(tracking.incidents, isEmpty);
    expect(tracking.cancelled, isEmpty);
    expect(
      find.text('Removed from this phone. No other phone has it.'),
      findsOneWidget,
    );
  });

  testWidgets('asks again when it was passed on meanwhile', (tester) async {
    tracking = FakeIncidentTracking([trackedSos()])..isPassedOnMeanwhile = true;
    await openReport(tester);
    await tapText(tester, 'Cancel this SOS');
    await tapText(tester, 'Delete');

    expect(find.text('Why do you cancel it?'), findsOneWidget);
    expect(find.textContaining('No other phone has it'), findsNothing);
    // The page below the question has a button with these words too.
    await tester.tap(find.text('I am safe now').last);
    await tester.pumpAndSettle();
    expect(tracking.cancelled, [
      ('inc_sos', CancellationReason.noLongerNeeded),
    ]);
  });

  testWidgets('does not claim a cancellation that failed', (tester) async {
    tracking = FakeIncidentTracking([relayedSos()])..failWrites = true;
    await openReport(tester);
    await tapText(tester, 'Cancel this SOS');
    await tapText(tester, 'It was a mistake');

    expect(find.text('It was not cancelled'), findsOneWidget);
    expect(find.text('Cancelled by you'), findsNothing);
  });

  testWidgets('a cancelled report says how far the cancellation came', (
    tester,
  ) async {
    tracking = FakeIncidentTracking([
      trackedSos(
        canBeRemoved: false,
        updates: [
          trackedUpdate(state: ReceiptState.cancelled),
          trackedUpdate(
            kind: IncidentUpdateKind.cancelled,
            savedAt: trackingNow,
            cancellationReason: CancellationReason.mistake,
          ),
        ],
      ),
    ]);
    await openReport(tester);

    expect(find.text('Cancelled by you'), findsNWidgets(2));
    expect(
      find.textContaining('other phones may still show the report'),
      findsOneWidget,
    );
    expect(find.text('Cancel this SOS'), findsNothing);
    expect(find.text('Add information'), findsNothing);
    expect(find.text('Correct it'), findsNothing);
  });

  testWidgets('says that the coordinator does not have the correction', (
    tester,
  ) async {
    tracking = FakeIncidentTracking([
      trackedSos(
        canBeRemoved: false,
        updates: [
          trackedUpdate(state: ReceiptState.acknowledged),
          trackedUpdate(
            kind: IncidentUpdateKind.corrected,
            savedAt: trackingNow,
          ),
        ],
      ),
    ]);
    await openReport(tester);

    expect(
      find.textContaining('Your correction has not come as far yet.'),
      findsOneWidget,
    );
  });

  group('adding and correcting', () {
    testWidgets('asks only for what fits', (tester) async {
      tracking = FakeIncidentTracking([
        trackedSos(
          details: const IncidentDetails(
            place: ReportedPlace(words: 'Low crossing'),
            hasImmediateHazard: true,
          ),
        ),
      ]);
      await openReport(tester);
      expect(find.text('Is the danger still there?'), findsOneWidget);
      expect(
        find.text(
          'kind of emergency, if you can move, what happened, people affected, '
          'injured or trapped, accessibility or medical needs',
        ),
        findsOneWidget,
      );

      await tapText(tester, 'Add information');
      expect(find.text('Can you move?'), findsOneWidget);
      expect(find.text('Place or landmark'), findsNothing);
      expect(find.text('Is the danger still there?'), findsNothing);
      // Only a report has it.
      expect(find.text('How urgent is it?'), findsNothing);
      // An answer that nobody gave is not shown as a no.
      for (final group in tester.widgetList<RadioGroup<bool>>(
        find.byType(RadioGroup<bool>),
      )) {
        expect(group.groupValue, isNull);
      }
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tapText(tester, 'Correct it');
      expect(find.text('Can you move?'), findsNothing);
      expect(find.text('Place or landmark'), findsOneWidget);
      expect(
        tester
            .widget<RadioGroup<bool>>(find.byType(RadioGroup<bool>))
            .groupValue,
        isTrue,
      );
      await tapText(tester, 'No');
      await tapText(tester, 'Save correction');
      expect(tracking.corrected.single.$2.hasImmediateHazard, isFalse);
      expect(tracking.corrected.single.$2.place.words, 'Low crossing');
    });

    testWidgets('an SOS that says nothing has nothing to correct', (
      tester,
    ) async {
      tracking = FakeIncidentTracking([trackedSos()]);
      await openReport(tester);
      expect(find.text('Add information'), findsOneWidget);
      expect(find.text('Correct it'), findsNothing);
    });

    testWidgets('keeps the save button above the keyboard', (tester) async {
      tracking = FakeIncidentTracking([trackedSos()]);
      await openReport(tester);
      await tapText(tester, 'Add information');
      final bottom = tester.getSize(find.byType(CorrectionPage)).height - 250;
      tester.view.viewInsets = FakeViewPadding(
        bottom: 250 * tester.view.devicePixelRatio,
      );
      addTearDown(tester.view.reset);
      await tester.pumpAndSettle();

      expect(
        tester.getRect(find.text('Add to my SOS')).bottom,
        lessThan(bottom),
      );
    });

    group('the position', () {
      final reader = FakePositionReader();
      final exact = Position(
        addis,
        accuracyMeters: 18,
        capturedAt: trackingNow.subtract(const Duration(minutes: 4)),
        source: PositionSource.gps,
      );
      PositionTools tools() => positionTools(reader, clock: () => trackingNow);
      TrackedIncident sosWith(ReportedPlace place) =>
          trackedSos(details: IncidentDetails(place: place));

      testWidgets('is shown with its accuracy and age', (tester) async {
        for (final (place, lines) in [
          (
            ReportedPlace(words: 'At the gate', position: exact),
            ['At the gate', 'Your position', 'Within about 18 m. 4 min ago'],
          ),
          (
            ReportedPlace(position: exact.rounded()),
            ['Your position', 'Within about 500 m. 4 min ago'],
          ),
          (const ReportedPlace(isWithheld: true), ['No position']),
        ]) {
          tracking = FakeIncidentTracking([sosWith(place)]);
          await openReport(tester);
          for (final line in lines) {
            expect(find.textContaining(line), findsWidgets, reason: line);
          }
        }
      });

      testWidgets('can be added to words, and the words stay', (tester) async {
        tracking = FakeIncidentTracking([
          sosWith(const ReportedPlace(words: 'At the gate')),
        ]);
        await openReport(tester, position: tools());
        await tapText(tester, 'Add information');
        expect(find.text('Place or landmark'), findsNothing);
        expect(find.text('No position'), findsNothing);
        expect(reader.listeners, 0);
        await tapText(tester, 'Where I am, exactly');
        reader.find(measured(accuracy: 12));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Add to my SOS'));
        await tester.pumpAndSettle();
        final place = tracking.corrected.single.$2.place;
        expect(place.words, 'At the gate');
        expect(place.position!.accuracyMeters, 12);
        expect(reader.listeners, 0);
      });

      testWidgets('is not asked again when only the words are missing', (
        tester,
      ) async {
        tracking = FakeIncidentTracking([
          sosWith(ReportedPlace(position: exact)),
        ]);
        await openReport(tester, position: tools());
        await tapText(tester, 'Add information');
        expect(find.text('Place or landmark'), findsOneWidget);
        expect(find.text('Where I am, exactly'), findsNothing);
      });

      testWidgets('that was said already stays until there is a new one', (
        tester,
      ) async {
        tracking = FakeIncidentTracking([
          sosWith(ReportedPlace(position: exact.rounded())),
        ]);
        await openReport(tester, position: tools());
        await tapText(tester, 'Correct it');
        await tapText(tester, 'Where I am, exactly');
        // Nothing was found, and nothing is lost.
        await tester.pump(const Duration(minutes: 1));
        await tester.pumpAndSettle();
        final button = find.widgetWithText(FilledButton, 'Save correction');
        expect(tester.widget<FilledButton>(button).onPressed, isNull);
      });
    });

    testWidgets('saves only after something changed', (tester) async {
      tracking = FakeIncidentTracking([trackedSos()]);
      await openReport(tester);
      await tapText(tester, 'Add information');

      await tester.tap(find.text('Add to my SOS'));
      await tester.pumpAndSettle();
      expect(tracking.corrected, isEmpty);

      await tester.enterText(
        find.byType(TextFormField).first,
        'Roof of the school',
      );
      await tester.ensureVisible(find.byTooltip('One more'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('One more'));
      await tester.pumpAndSettle();
      expect(find.text('People affected: 1'), findsOneWidget);
      await tester.tap(find.text('Add to my SOS'));
      await tester.pumpAndSettle();

      final (incidentId, details) = tracking.corrected.single;
      expect(incidentId, 'inc_sos');
      expect(details.place.words, 'Roof of the school');
      expect(details.peopleAffected, 1);
      expect(details.hasInjuredOrTrapped, isNull);
      expect(find.text('Add to my SOS'), findsNothing);
    });

    testWidgets('keeps the text when saving failed', (tester) async {
      tracking = FakeIncidentTracking([trackedSos()])..failWrites = true;
      await openReport(tester);
      await tapText(tester, 'Add information');
      await tester.enterText(
        find.byType(TextFormField).last,
        'Two people on the roof',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add to my SOS'));
      await tester.pumpAndSettle();

      expect(find.text('The correction was not saved'), findsOneWidget);
      expect(find.text('Two people on the roof'), findsOneWidget);
    });
  });

  testWidgets('every page fits a small phone with very large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    tracking = FakeIncidentTracking([relayedSos()]);
    await openReport(tester);
    await tapText(tester, 'Cancel this SOS');
    await tapText(tester, 'Do not cancel it');
    await tapText(tester, 'Add information');
    expect(find.text('Add to my SOS'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
