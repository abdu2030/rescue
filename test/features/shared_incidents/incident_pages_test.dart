import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/core/position/map_point.dart';
import 'package:rescue/features/account/account.dart';
import 'package:rescue/features/shared_incidents/shared_incidents.dart';
import 'package:rescue/features/synchronisation/synchronisation.dart';
import 'package:rescue/l10n/texts.dart';

import '../../support/fake_positions.dart';
import '../../support/fake_sync.dart';
import '../../support/incidents_page.dart';

void main() {
  const me = IncidentsOnPhone.me;
  const people = IncidentQuestion.peopleAffected;
  final gate = pinAt(MapPoint(8.995, 38.79), accuracyMeters: 20);
  late IncidentsOnPhone page;

  Future<void> open(
    WidgetTester tester, {
    String role = 'responder',
    List<SyncChange> changes = const [],
    Widget Function(Widget page)? around,
  }) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 2400);
    addTearDown(tester.view.reset);
    page = await IncidentsOnPhone.open(role: role);
    addTearDown(page.close);
    await page.fetch([
      if (role == 'responder')
        await assigned(me, content: {'incidentId': testIncident}),
      ...changes,
    ]);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: RescueLocalizations.localizationsDelegates,
        home: around == null ? page.list() : around(page.list()),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  Finder saying(String text) => find.textContaining(text);

  Future<List<SyncChange>> threeAndFive() async => [
    await said(
      'acc_dawit',
      '1',
      answers: const {
        people: IncidentAnswer(3),
        IncidentQuestion.incidentType: IncidentAnswer('flood'),
      },
      note: 'The road is under water.',
    ),
    await said('acc_sara', '2', answers: const {people: IncidentAnswer(5)}),
  ];

  Future<IncidentChange> lastSaid() async => IncidentChange.read(
    (await page.storage.stock.waiting(me)).last.message.payload,
  )!;

  testWidgets('a member answers a question, and nothing claims too much', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, 'Emergency');
    expect(find.text('Check the bridge'), findsOneWidget);
    expect(find.text('Nobody said it yet.'), findsNWidgets(8));

    await tap(tester, 'How many people need help?');
    final save = find.widgetWithText(FilledButton, 'Save answer');
    bool canSave() => tester.widget<FilledButton>(save).onPressed != null;
    expect(canSave(), isFalse);
    for (final wrong in ['many', '1000', '-1', '2.5']) {
      await tester.enterText(find.byType(TextField), wrong);
      await tester.pump();
      expect(canSave(), isFalse, reason: wrong);
      expect(find.text('Write a number from 0 to 999.'), findsOneWidget);
    }
    await tester.enterText(find.byType(TextField), '12');
    await tester.pump();
    await tap(tester, 'Save answer');

    expect(find.text('12'), findsOneWidget);
    expect(find.text('Not confirmed yet'), findsOneWidget);
    expect(saying('You, Just now'), findsOneWidget);
    expect((await lastSaid()).answers[people]!.value, 12);
  });

  testWidgets('a member sees both answers, and decides nothing', (
    tester,
  ) async {
    await open(tester, changes: await threeAndFive());
    expect(find.text('1 question is open'), findsOneWidget);
    await tap(tester, 'Flood');
    expect(find.text('Members say different things'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(saying('A coordinator decides'), findsOneWidget);
    expect(find.text('Decide'), findsNothing);

    await tap(tester, 'Say what you know');
    expect(
      find.text(
        'Your answer stands next to the others. A coordinator decides.',
      ),
      findsOneWidget,
    );
    await tester.tap(saying('5\n'));
    await tester.pump();
    await tap(tester, 'Save answer');

    final change = await lastSaid();
    expect(change.isDecision, isFalse);
    expect(change.answers[people]!.value, 5);
    expect(find.text('Members say different things'), findsOneWidget);
    expect(saying('You, Just now'), findsOneWidget);
  });

  testWidgets('a coordinator decides, and everything stays readable', (
    tester,
  ) async {
    await open(tester, role: 'coordinator', changes: await threeAndFive());
    await tap(tester, 'Flood');
    await tap(tester, 'Decide');
    await tester.tap(saying('3\n'));
    await tester.pump();
    await tap(tester, 'Save decision');

    expect((await lastSaid()).isDecision, isTrue);
    expect(find.text('Members say different things'), findsNothing);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('5'), findsNothing);

    await tap(tester, 'Everything that was said');
    expect(find.text('Decision of a coordinator'), findsOneWidget);
    expect(find.text('How many people need help? 3'), findsNWidgets(2));
    expect(find.text('How many people need help? 5'), findsOneWidget);
    expect(find.text('Kind of emergency: Flood'), findsOneWidget);
    expect(find.text('The road is under water.'), findsOneWidget);
  });

  testWidgets('every question can be answered', (tester) async {
    await open(tester);
    await tap(tester, 'Emergency');
    for (final (question, answer) in [
      ('Kind of emergency', 'Fire'),
      ('How urgent is it?', 'Life-threatening'),
      ('Is somebody hurt or trapped?', 'Yes'),
      ('Does somebody need extra help?', 'No'),
      ('Is the danger still there?', 'Yes'),
    ]) {
      await tap(tester, question);
      await tap(tester, answer);
      await tap(tester, 'Save answer');
    }
    await tap(tester, 'Place or landmark');
    await tester.enterText(find.byType(TextField), ' Bole,\u200b at the gate ');
    await tester.pump();
    await tap(tester, 'Save answer');
    page.chosenPoint = gate;
    await tap(tester, 'Point on the map');
    await tap(tester, 'Choose on the map');
    await tap(tester, 'Save answer');

    final picture = page.incident!.picture;
    expect(
      {
        for (final question in IncidentQuestion.values)
          question.name: picture.known(question),
      },
      {
        'incidentType': 'fire',
        'urgency': 'lifeThreatening',
        'peopleAffected': null,
        'hasInjuredOrTrapped': true,
        'hasAccessibilityNeeds': false,
        'hasImmediateHazard': true,
        'place': 'Bole, at the gate',
        'position': gate.toJson(),
      },
    );
  });

  testWidgets('a pin is on the map only after the person saved it', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, 'Emergency');
    expect(find.text('Show on the map'), findsNothing);
    await tap(tester, 'Point on the map');
    final save = find.widgetWithText(FilledButton, 'Save answer');
    // The person goes back from the map without a point.
    await tap(tester, 'Choose on the map');
    expect(tester.widget<FilledButton>(save).onPressed, isNull);

    page.chosenPoint = gate;
    await tap(tester, 'Choose on the map');
    final words =
        '8.99500, 38.79000. Within about 20 m. '
        'Just now (12:00\u00a0PM). '
        'Chosen on the map';
    expect(find.text(words), findsOneWidget);
    // The next time the map begins at this point.
    await tap(tester, 'Choose on the map');
    expect(page.askedFrom, [null, null, gate.point]);
    expect(await page.storage.stock.waiting(me), isEmpty);

    await tap(tester, 'Save answer');
    expect(find.text(words), findsOneWidget);
    await tap(tester, 'Show on the map');
    expect(page.shownOnMap, 1);
  });

  testWidgets('members can put it at different places', (tester) async {
    const pin = IncidentQuestion.position;
    final far = pinAt(gate.point.moved(400, 0), accuracyMeters: 20);
    await open(
      tester,
      changes: [
        await said(
          'acc_dawit',
          '1',
          answers: {pin: IncidentAnswer(gate.toJson())},
        ),
        await said(
          'acc_sara',
          '2',
          answers: {pin: IncidentAnswer(far.toJson())},
        ),
      ],
    );
    await tap(tester, 'Emergency');
    expect(find.text('Members say different things'), findsOneWidget);
    expect(
      find.textContaining('8.99500, 38.79000. Within about 20 m'),
      findsOneWidget,
    );
    expect(
      find.textContaining('8.99860, 38.79000. Within about 20 m'),
      findsOneWidget,
    );
  });

  testWidgets('a note is there for all, with a word about who reads it', (
    tester,
  ) async {
    await open(tester, changes: await threeAndFive());
    await tap(tester, 'Flood');
    await tap(tester, 'Write a note');
    expect(saying('whoever runs the server'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'The bridge\nis closed. ');
    await tester.pump();
    await tap(tester, 'Save note');

    expect(find.text('The bridge\nis closed.'), findsOneWidget);
    expect(find.text('The road is under water.'), findsOneWidget);
  });

  testWidgets('a full phone loses no words', (tester) async {
    await open(tester);
    await tap(tester, 'Emergency');
    await tap(tester, 'Write a note');
    await tester.enterText(find.byType(TextField), 'The bridge is closed.');
    await tester.pump();
    await page.storage.database.customStatement('''
      CREATE TRIGGER full BEFORE INSERT ON sync_commands
      BEGIN SELECT RAISE(ABORT, 'full'); END
    ''');
    await tap(tester, 'Save note');
    expect(find.text('This phone could not save it'), findsOneWidget);
    expect(find.text('The bridge is closed.'), findsOneWidget);

    await page.storage.database.customStatement('DROP TRIGGER full');
    await tap(tester, 'Save note');
    expect((await lastSaid()).note, 'The bridge is closed.');
  });

  testWidgets('says when something does not count, and leads to the reason', (
    tester,
  ) async {
    await open(tester);
    await page.controller.say(page.incident!, answers: {people: 4});
    await page.storage.stock.keepResults([
      CommandRefused(
        (await page.storage.stock.waiting(me)).single.id,
        CommandRefusal.notAllowed,
      ),
    ]);
    await tap(tester, 'Emergency');
    expect(find.text('4'), findsNothing);
    await tap(tester, 'Something you said does not count');
    expect(page.updatesOpened, 1);
  });

  testWidgets('goes when the task is over', (tester) async {
    await open(tester, changes: await threeAndFive());
    await tap(tester, 'Flood');
    await page.fetch([
      await assigned(
        me,
        content: {'incidentId': testIncident, 'isOpen': false},
      ),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('You do not see this emergency any more'), findsOneWidget);
    expect(find.text('The road is under water.'), findsNothing);
  });

  testWidgets('the lock covers what somebody types, and keeps it', (
    tester,
  ) async {
    late AccountController account;
    await open(tester, around: (_) => const SizedBox());
    account = await page.phone.open();
    addTearDown(account.dispose);
    await account.unlock(reason: 'test');
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        localizationsDelegates: RescueLocalizations.localizationsDelegates,
        home: LockedPage(
          account: account,
          child: const Material(child: TextField()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'The bridge is closed.');

    account.hideApp();
    page.phone.now = page.phone.now.add(const Duration(hours: 1));
    account.showApp();
    await tester.pumpAndSettle();
    expect(find.text('The bridge is closed.'), findsNothing);
    expect(find.text('Locked'), findsOneWidget);

    await account.unlock(reason: 'test');
    await tester.pumpAndSettle();
    expect(find.text('The bridge is closed.'), findsOneWidget);
    expect(find.text('Locked'), findsNothing);

    await account.signOut();
    await tester.pumpAndSettle();
    expect(
      find.text('The bridge is closed.', skipOffstage: false),
      findsNothing,
    );
  });
}
