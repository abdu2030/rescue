import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/app/theme/rescue_theme.dart';
import 'package:rescue/core/identifiers/short_code.dart';
import 'package:rescue/core/protocol/incident_payload.dart';
import 'package:rescue/core/protocol/receipt_state.dart';
import 'package:rescue/design_system/components/sos_band.dart';
import 'package:rescue/design_system/components/touch_pause.dart';
import 'package:rescue/features/incident_reporting/domain/entities/sos_answer.dart';
import 'package:rescue/features/incident_reporting/domain/incident_reporting_services.dart';
import 'package:rescue/features/incident_reporting/presentation/pages/sos_screen.dart';
import 'package:rescue/features/position/position.dart';
import 'package:rescue/l10n/texts.dart';
import 'package:rescue_device/device_reading.dart';

import '../../../../support/evidence_fakes.dart';
import '../../../../support/fake_positions.dart';
import '../../../../support/rescue_fonts.dart';
import '../../../../support/tracking_fakes.dart';

void main() {
  late FakeSosOutbox sos;
  late FakeIncidentTracking tracking;
  setUpAll(loadRescueFonts);
  setUp(() {
    sos = FakeSosOutbox();
    tracking = FakeIncidentTracking([]);
  });

  Future<void> openScreen(
    WidgetTester tester, {
    Future<IncidentReportingServices> Function()? openServices,
    double textScale = 1,
    PositionTools? position,
    PositionChoice choice = PositionChoice.exact,
  }) async {
    // A small phone.
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: RescueLocalizations.localizationsDelegates,
        theme: RescueTheme.light(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: SosScreen(
          callRow: const Text('Call row'),
          isSilent: false,
          onSilent: (_) {},
          position: position ?? noPosition,
          readPositionChoice: () async => choice,
          follow: followIn(tracking),
          openServices:
              openServices ??
              () async =>
                  IncidentReportingServices(drafts: FakeDraftStore(), sos: sos),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  /// Longer than the short pause in which a new question ignores touches.
  Future<void> pause(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(TouchPause.time);
  }

  Future<void> answer(WidgetTester tester, String text) async {
    await pause(tester);
    await tester.ensureVisible(find.text(text));
    await tester.pump();
    await tester.tap(find.text(text));
    await tester.pump();
  }

  Future<void> skipAll(WidgetTester tester) async {
    for (final _ in SosQuestion.values) {
      await answer(tester, 'Skip');
    }
  }

  testWidgets('says that it is saved only after it is stored', (tester) async {
    final opening = Completer<IncidentReportingServices>();
    await openScreen(tester, openServices: () => opening.future);
    expect(find.text('Saving your SOS'), findsOneWidget);
    expect(find.textContaining('saved'), findsNothing);

    opening.complete(
      IncidentReportingServices(drafts: FakeDraftStore(), sos: sos),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('SOS saved on this phone'), findsOneWidget);
    expect(find.text('Practice version'), findsOneWidget);
    for (final claim in ['Sent', 'Delivered', 'Received']) {
      expect(find.textContaining(claim), findsNothing);
    }
    await tester.pump(const Duration(seconds: 11));
  });

  testWidgets('counts down and is active then', (tester) async {
    await openScreen(tester);
    expect(find.textContaining('in 10 seconds'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    expect(find.textContaining('in 7 seconds'), findsOneWidget);
    expect(find.text('I am safe now'), findsNothing);

    await tester.pump(const Duration(seconds: 7));
    expect(find.textContaining('seconds.'), findsNothing);
    expect(find.text('SOS is active'), findsOneWidget);
    expect(find.textContaining('Nobody has confirmed it yet.'), findsOneWidget);
    expect(find.text('I am safe now'), findsOneWidget);
    expect(sos.saved, hasLength(1));
  });

  testWidgets('cancels, and can save a new one after a mistake', (
    tester,
  ) async {
    await openScreen(tester);
    await answer(tester, 'Fire');
    await tester.tap(find.text('Cancel SOS'));
    await tester.pump();
    await tester.pump();

    expect(sos.cancelled, ['inc_sos_1']);
    expect(find.text('SOS cancelled'), findsOneWidget);
    expect(find.text('Can you move?'), findsNothing);
    await tester.pump(const Duration(seconds: 11));
    expect(find.text('SOS cancelled'), findsOneWidget);

    await tester.tap(find.text('Save a new SOS'));
    await tester.pump();
    await tester.pump();
    expect(sos.saved, hasLength(2));
    expect(find.text('SOS saved on this phone'), findsOneWidget);
    expect(find.text('What happened?'), findsOneWidget);
    await tester.pump(const Duration(seconds: 11));
  });

  testWidgets('does not claim a cancellation that failed', (tester) async {
    sos.failCancel = true;
    await openScreen(tester);
    await tester.tap(find.text('Cancel SOS'));
    await tester.pump();

    expect(find.text('Your SOS did not change'), findsOneWidget);
    expect(find.text('SOS saved on this phone'), findsOneWidget);
    await tester.pump(const Duration(seconds: 11));
  });

  testWidgets('says that a cancellation follows an SOS that was passed on', (
    tester,
  ) async {
    sos.wasPassedOn = true;
    await openScreen(tester);
    await tester.tap(find.text('Cancel SOS'));
    await tester.pump();

    expect(find.text('SOS cancelled'), findsOneWidget);
    expect(find.textContaining('No other phone has it'), findsNothing);
    expect(
      find.textContaining('A signed cancellation is saved on this phone'),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 11));
  });

  testWidgets('can skip the waiting time', (tester) async {
    await openScreen(tester);
    await tester.tap(find.text('Do not wait'));
    await tester.pump();

    expect(sos.released, ['inc_sos_1']);
    expect(find.text('SOS is active'), findsOneWidget);
    await pause(tester);
  });

  testWidgets('says clearly when nothing was stored, and retries', (
    tester,
  ) async {
    sos.failWrites = true;
    await openScreen(tester);
    expect(find.text('SOS not saved'), findsOneWidget);
    expect(find.text('SOS saved on this phone'), findsNothing);
    expect(find.text('Call row'), findsOneWidget);

    sos.failWrites = false;
    await tester.tap(find.text('Try again'));
    await tester.pump();
    await tester.pump();
    expect(find.text('SOS saved on this phone'), findsOneWidget);
    await tester.pump(const Duration(seconds: 11));
  });

  testWidgets('never claims to be saved without encrypted storage', (
    tester,
  ) async {
    await openScreen(
      tester,
      openServices: () async =>
          IncidentReportingServices(drafts: FakeDraftStore()),
    );
    expect(find.text('SOS not saved'), findsOneWidget);
  });

  testWidgets('four questions add four answers', (tester) async {
    await openScreen(tester);
    expect(find.textContaining('Question 1 of 4.'), findsOneWidget);
    await answer(tester, 'Collapse or landslide');
    expect(find.textContaining('Question 2 of 4.'), findsOneWidget);
    await answer(tester, 'No, I am trapped');
    await answer(tester, '6 or more');
    await answer(tester, 'Yes');
    await tester.pump();

    expect(sos.answers, [
      isA<WhatHappened>().having(
        (answer) => answer.type,
        'type',
        IncidentType.buildingCollapse,
      ),
      isA<CanYouMove>().having(
        (answer) => answer.mobility,
        'mobility',
        PersonMobility.trapped,
      ),
      isA<HowManyPeople>()
          .having((answer) => answer.count, 'count', 6)
          .having((answer) => answer.orMore, 'orMore', isTrue),
      isA<IsDangerNear>().having((answer) => answer.isNear, 'isNear', isTrue),
    ]);
    // Everything that the person said, and what is proven about it.
    expect(find.text('No, I am trapped'), findsOneWidget);
    expect(find.text('6 or more'), findsOneWidget);
    expect(find.text(shortCodeFor('inc_sos_1')), findsOneWidget);
    expect(find.text('Saved on this phone'), findsOneWidget);
    expect(find.text('Not yet'), findsNWidgets(4));
    expect(find.text('37 %'), findsOneWidget);
    expect(find.text('Call row'), findsOneWidget);
    await tester.pump(const Duration(seconds: 11));
  });

  testWidgets('follows every proof while the page is open', (tester) async {
    await openScreen(tester);
    await skipAll(tester);
    await tester.pump(const Duration(seconds: 11));
    await tester.enterText(find.byType(TextField), 'behind the school');
    expect(
      find.text('Nobody has confirmed it yet. Keep this phone on.'),
      findsOne,
    );

    DateTime ago(int minutes) =>
        trackingNow.subtract(Duration(minutes: minutes));
    final receipts = <(ReceiptState, DateTime)>[];
    Future<void> prove(ReceiptState state, DateTime at) async {
      receipts.add((state, at));
      tracking.say(
        trackedSos(
          incidentId: 'inc_sos_1',
          updates: [
            trackedUpdate(state: state, receipts: [...receipts]),
          ],
        ),
      );
      await tester.pumpAndSettle();
    }

    await prove(ReceiptState.relayed, ago(9));
    await prove(ReceiptState.relayed, ago(8));
    expect(
      find.text('2 phones nearby are carrying it. Keep this phone on.'),
      findsOne,
    );
    expect(find.text('Carrying it for you'), findsOne);
    expect(find.textContaining('Only this phone has it'), findsNothing);
    expect(find.text('Not yet'), findsNWidgets(3));

    await prove(ReceiptState.uploaded, ago(5));
    await prove(ReceiptState.received, ago(4));
    expect(
      find.text('Received by the coordination centre. Keep this phone on.'),
      findsOne,
    );
    expect(find.text('Has received it. Signature checked.'), findsOne);
    expect(find.text('Not yet'), findsOne);
    await prove(ReceiptState.acknowledged, ago(2));
    expect(find.text('Seen by a coordinator. Keep this phone on.'), findsOne);
    expect(find.text('Not yet'), findsNothing);

    // What the person was writing is still there.
    expect(find.text('behind the school'), findsOne);
  });

  testWidgets('every question can be skipped', (tester) async {
    await openScreen(tester);
    await skipAll(tester);
    expect(find.text('Not answered'), findsNWidgets(4));
    expect(sos.answers, isEmpty);

    await answer(tester, 'Change my answers');
    await answer(tester, 'Flood');
    expect(sos.answers.single, isA<WhatHappened>());
    await tester.pump(const Duration(seconds: 11));
  });

  testWidgets('a second tap does not answer the next question', (tester) async {
    await openScreen(tester);
    await pause(tester);
    final place = tester.getCenter(find.text('Fire'));
    await tester.tapAt(place);
    await tester.pump(const Duration(milliseconds: 150));
    await tester.tapAt(place);
    await tester.pump(const Duration(milliseconds: 150));
    await tester.tapAt(place);
    await tester.pump();

    expect(sos.answers, hasLength(1));
    expect(find.text('Can you move?'), findsOneWidget);

    // After the pause, the same place is an answer.
    await tester.pump(TouchPause.time);
    await tester.tapAt(place);
    await tester.pump();
    expect(sos.answers, hasLength(2));
    await tester.pump(const Duration(seconds: 11));
  });

  testWidgets('the place is added in the words of the person', (tester) async {
    await openScreen(tester);
    await skipAll(tester);
    Future<void> add() async {
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Add to my SOS'));
      await tester.pump();
      await tester.tap(find.text('Add to my SOS'));
      await tester.pump();
      await tester.pump();
    }

    await add();
    expect(sos.answers, isEmpty);

    await tester.enterText(find.byType(TextField), '  Behind the school ');
    await tester.pump();
    await add();
    expect(
      sos.answers.single,
      isA<WhereYouAre>().having(
        (answer) => answer.place.words,
        'place',
        'Behind the school',
      ),
    );
    expect(find.text('Added to your SOS'), findsOneWidget);
    await tester.pump(const Duration(seconds: 11));
  });

  group('the position', () {
    final reader = FakePositionReader();
    late PositionTools tools;
    final opened = <SettingsPage>[];
    setUp(() {
      opened.clear();
      reader
        ..access = PositionAccess.ready
        ..answer = null
        ..questions = 0
        ..last = const [];
      tools = positionTools(
        reader,
        opened: opened,
        clock: () => DateTime(2026, 8, 7, 14, 18),
      );
    });

    testWidgets('says what others will read, and since when', (tester) async {
      reader.last = [measured(age: const Duration(minutes: 9))];
      await openScreen(tester, position: tools);
      expect(find.text('Your SOS says where you are'), findsOneWidget);
      expect(
        find.textContaining('Within about 18 m. 9 min ago (2:09\u00a0PM)'),
        findsOneWidget,
      );
      // The first question is still on the screen of a small phone.
      await pause(tester);
      expect(find.text('What happened?').hitTestable(), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('is not told while it is not stored', (tester) async {
      await openScreen(tester, position: tools);
      sos.failAnswers = true;
      reader.find(measured());
      await tester.pump();
      await tester.pump();
      expect(find.text('Your SOS says where you are'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('asks for the permission only after a press', (tester) async {
      reader
        ..access = PositionAccess.needsPermission
        ..answer = PositionAccess.ready;
      await openScreen(tester, position: tools);
      expect(find.text('SOS saved on this phone'), findsOneWidget);
      expect(reader.questions, 0);
      await pause(tester);
      expect(find.text('Allow it').hitTestable(), findsOneWidget);
      await answer(tester, 'Allow it');
      await tester.pump();
      expect((reader.questions, reader.listeners), (1, 1));
      reader.find(measured());
      await tester.pump();
      await tester.pump();
      expect(find.text('Your SOS says where you are'), findsOneWidget);
      expect(sos.answers, hasLength(1));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('leads to the settings of the phone', (tester) async {
      reader.access = PositionAccess.off;
      await openScreen(tester, position: tools);
      await answer(tester, 'Open location settings');
      expect(opened, [SettingsPage.position]);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('can be added later by somebody who gives none', (
      tester,
    ) async {
      reader.last = [measured()];
      await openScreen(tester, position: tools, choice: PositionChoice.none);
      expect(find.text('Your SOS gives no position'), findsOneWidget);
      await skipAll(tester);
      await pause(tester);
      expect(sos.answers, isEmpty);
      await answer(tester, 'Where I am, about 500\u00a0m');
      await tester.pump();
      final told = sos.answers.single as WhereYouAre;
      expect(told.place.position!.isRounded, isTrue);
      await tester.pumpWidget(const SizedBox());
    });
  });

  testWidgets('says when an answer was not saved, and tries again in order', (
    tester,
  ) async {
    sos.failAnswers = true;
    await openScreen(tester);
    await answer(tester, 'Fire');
    await tester.pump();
    expect(find.text('Your answer was not saved'), findsOneWidget);
    expect(find.text('SOS saved on this phone'), findsOneWidget);

    sos.failAnswers = false;
    await answer(tester, 'Yes, but I am hurt');
    await tester.pump();
    expect(find.text('Your answer was not saved'), findsNothing);
    expect(sos.answers.map((answer) => answer.runtimeType), [
      WhatHappened,
      CanYouMove,
    ]);
    await tester.pump(const Duration(seconds: 11));
  });

  testWidgets('leaving keeps the answers that are on their way', (
    tester,
  ) async {
    sos.answersReady = Completer();
    await openScreen(tester);
    await answer(tester, 'Fire');
    await answer(tester, 'Yes');
    await tester.pumpWidget(const SizedBox());
    expect(sos.answers, isEmpty);

    sos.answersReady!.complete();
    await tester.pump();
    expect(sos.answers, hasLength(2));
  });

  testWidgets('nothing is added after a cancellation', (tester) async {
    sos.answersReady = Completer();
    await openScreen(tester);
    await answer(tester, 'Fire');
    // It stays in view while the questions move.
    await tester.tap(find.text('Cancel SOS'));
    await tester.pump();
    expect(sos.cancelled, isEmpty, reason: 'the answer comes first');
    await answer(tester, 'Yes');

    sos.answersReady!.complete();
    await tester.pump();
    await tester.pump();
    expect(sos.answers, hasLength(1));
    expect(sos.cancelled, hasLength(1));
    await tester.pump(const Duration(seconds: 11));
  });

  group('I am safe now', () {
    Future<void> press(WidgetTester tester, String choice) async {
      await tester.pump(const Duration(seconds: 11));
      await tester.tap(find.text('I am safe now'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(choice));
      await tester.pumpAndSettle();
    }

    testWidgets('ends the SOS after a question', (tester) async {
      await openScreen(tester);
      await press(tester, 'No, keep my SOS');
      expect(find.text('SOS is active'), findsOneWidget);

      await press(tester, 'Yes, I am safe');
      expect(sos.ended, ['inc_sos_1']);
      expect(sos.cancelled, isEmpty);
      expect(find.text('Your SOS has ended'), findsOneWidget);
      expect(tester.widget<SosBand>(find.byType(SosBand)).isActive, isFalse);
    });

    testWidgets('knows a mistake from being safe', (tester) async {
      await openScreen(tester);
      await press(tester, 'It was a mistake');
      expect(sos.ended, isEmpty);
      expect(sos.cancelled, ['inc_sos_1']);
    });

    testWidgets('claims nothing when it was not stored', (tester) async {
      sos.failCancel = true;
      await openScreen(tester);
      await press(tester, 'Yes, I am safe');
      expect(find.text('Your SOS did not change'), findsOneWidget);
      expect(find.text('SOS is active'), findsOneWidget);
    });
  });

  testWidgets('keeps large buttons with very large text', (tester) async {
    await openScreen(tester, textScale: 2);
    await pause(tester);
    for (final label in ['Cancel SOS', 'Do not wait', 'Skip']) {
      final button = find.ancestor(
        of: find.text(label),
        matching: find.bySubtype<ButtonStyleButton>(),
      );
      expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
      expect(button.hitTestable(), findsOneWidget);
    }

    // The next question comes into view by itself.
    await answer(tester, 'Other emergency');
    await pause(tester);
    expect(find.text('Can you move?').hitTestable(), findsOneWidget);
    await tester.pump(const Duration(seconds: 11));
  });
}
