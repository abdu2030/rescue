import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/features/account/account.dart';
import 'package:rescue/features/shared_incidents/shared_incidents.dart';
import 'package:rescue/features/synchronisation/synchronisation.dart';
import 'package:rescue/l10n/texts.dart';
import 'package:rescue_device/device_reading.dart';

import '../../support/fake_sync.dart';
import '../../support/updates_page.dart';

void main() {
  const me = SyncStockOnPhone.accountId;
  late UpdatesOnPhone page;

  Future<void> open(
    WidgetTester tester, {
    FutureOr<void> Function()? before,
  }) async {
    page = await UpdatesOnPhone.open();
    addTearDown(page.close);
    await before?.call();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: RescueLocalizations.localizationsDelegates,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!,
        ),
        home: page.screen(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester, String label) async {
    final button = find.text(label);
    await tester.ensureVisible(button);
    await tester.pump();
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  Future<String> sayFivePeople() async {
    await page.storage.stock.write([
      NewCommand.incidentChange(
        IncidentChange(
          accountId: me,
          incidentId: testIncident,
          answers: const {IncidentQuestion.peopleAffected: IncidentAnswer(5)},
          note: 'The bridge is closed.',
        ),
        organisationId: 'org_fire',
      ),
    ]);
    return (await page.storage.stock.waiting(me)).last.id;
  }

  testWidgets('what the person said about an emergency waits here', (
    tester,
  ) async {
    await open(tester, before: sayFivePeople);
    expect(find.text('What you said about emergencies'), findsOneWidget);
    expect(find.text('How many people need help? 5'), findsOneWidget);
    expect(find.text('The bridge is closed.'), findsOneWidget);
    expect(find.text('Only on this phone'), findsOneWidget);
    // It says nothing about when the person can help.
    expect(find.text('You have not said it yet.'), findsOneWidget);

    await press(tester, 'Do not send it');
    expect(find.text('What you said about emergencies'), findsNothing);

    await sayFivePeople();
    await press(tester, 'Update now');
    expect(page.server.received, hasLength(1));
    expect(find.text('What you said about emergencies'), findsNothing);
  });

  testWidgets('what the server did not take stays readable', (tester) async {
    await open(
      tester,
      before: () async => page.server.refuses[await sayFivePeople()] =
          CommandRefusal.notAllowed,
    );
    await press(tester, 'Update now');
    expect(find.text('The server did not take it'), findsOneWidget);
    expect(find.text('How many people need help? 5'), findsOneWidget);
    expect(find.text('Do not send it'), findsNothing);
  });

  testWidgets('a task opens its emergency', (tester) async {
    await open(
      tester,
      before: () async => page.server.pages['org_fire'] = [
        syncPage(
          'one',
          changes: [
            await assigned(me, content: {'incidentId': testIncident}),
            await assigned(me, number: '2', content: {'title': 'Bring water'}),
          ],
        ),
      ],
    );
    await press(tester, 'Update now');
    await press(tester, 'Check the bridge');
    expect(page.opened, [('org_fire', testIncident)]);
    await press(tester, 'Bring water');
    expect(page.opened, hasLength(1));
  });

  Future<void> sayFourHours(WidgetTester tester) async {
    await press(tester, 'Say how long');
    await press(tester, '4 hours');
  }

  testWidgets('says "I can help", and when the server has it', (tester) async {
    await open(tester);
    expect(find.text('No update yet'), findsOneWidget);
    expect(find.text('Fire brigade of Bole'), findsOneWidget);
    expect(find.text('You have not said it yet.'), findsOneWidget);

    await press(tester, 'Say how long');
    expect(
      find.text('How long can you help Fire brigade of Bole?'),
      findsOneWidget,
    );
    await press(tester, 'Change nothing');
    expect(find.text('You have not said it yet.'), findsOneWidget);

    await sayFourHours(tester);
    expect(find.text('You said: I can help until 16:00.'), findsOneWidget);
    // Nobody has it, so nothing may say that it was sent.
    expect(find.text('Only on this phone'), findsOneWidget);
    expect(find.text('Something still waits here'), findsOneWidget);

    await press(tester, 'Update now');
    expect(find.text('The server has it'), findsOneWidget);
    expect(find.text('Up to date'), findsOneWidget);
    expect(find.text('Do not send it'), findsNothing);

    await press(tester, 'Say how long');
    await press(tester, 'I cannot help now');
    expect(find.text('You said: I cannot help now.'), findsOneWidget);

    // Then the earlier one still counts, because the server has it.
    await press(tester, 'Do not send it');
    expect(find.text('You said: I can help until 16:00.'), findsOneWidget);
    expect(find.text('The server has it'), findsOneWidget);
    page.phone.now = page.phone.now.add(const Duration(hours: 5));
    await page.controller.refresh();
    await tester.pumpAndSettle();
    expect(find.text('The time that you said is over.'), findsOneWidget);
  });

  testWidgets('can be taken back until it leaves', (tester) async {
    await open(tester);
    await sayFourHours(tester);
    await press(tester, 'Do not send it');
    expect(find.text('You have not said it yet.'), findsOneWidget);

    await sayFourHours(tester);
    final told = page.controller.told;
    page.server.problems.add(const AccountException(AccountProblem.noAnswer));
    await press(tester, 'Update now');
    expect(find.text('Not confirmed yet'), findsOneWidget);
    expect(find.text('Do not send it'), findsNothing);

    // It left in the moment in which the person pressed the button.
    await page.controller.takeBack(told);
    await tester.pumpAndSettle();
    expect(find.text('It was on its way already'), findsOneWidget);
  });

  testWidgets('every problem says what comes next and what helps', (
    tester,
  ) async {
    await open(tester);
    for (final (problem, title, note) in [
      (
        AccountProblem.noAnswer,
        'The server did not answer',
        'Nothing is lost. This phone tries again by itself: 12:00. '
            'Or press “Update now”.',
      ),
      (
        AccountProblem.notBelieved,
        'Something else answered',
        'This phone tries again by itself: 12:00. '
            'If the Wi-Fi network wants you to sign in, do that first.',
      ),
      (
        AccountProblem.refused,
        'The server said no',
        'This phone tries again by itself: 12:15. '
            'If it stays like this, look for an update of this app.',
      ),
      (
        AccountProblem.busy,
        'The server has too much to do',
        'This phone goes on by itself: 12:02. You need not do anything.',
      ),
    ]) {
      page.server.problems.add(AccountException(problem));
      await press(tester, 'Update now');
      expect(find.text(title), findsOneWidget, reason: problem.name);
      expect(find.text(note), findsOneWidget, reason: problem.name);
    }
  });

  testWidgets('says that there is no internet', (tester) async {
    await open(tester, before: () => page.internet = InternetAccess.none);
    await press(tester, 'Update now');
    expect(find.text('No internet'), findsOneWidget);
    page.internet = InternetAccess.working;
    await press(tester, 'Update now');
    expect(find.text('Up to date'), findsOneWidget);
  });

  testWidgets('a round can be stopped', (tester) async {
    await open(tester);
    page.server.answering = Completer();
    await tester.tap(find.text('Update now'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Updating now'), findsOneWidget);
    expect(find.text('Update now'), findsNothing);
    await press(tester, 'Stop');
    expect(find.text('Updating now'), findsNothing);
    expect(find.text('Update now'), findsOneWidget);
  });

  testWidgets('what the server did not take can be said again', (tester) async {
    await open(tester);
    await sayFourHours(tester);
    for (final (reason, title) in [
      (CommandRefusal.notKnown, 'The server cannot take it yet'),
      (CommandRefusal.notAllowed, 'The server did not take it'),
      (CommandRefusal.tooOld, 'It came too late'),
      (CommandRefusal.notValid, 'The server could not read it'),
    ]) {
      page.server.refuses[page.controller.told.single.id] = reason;
      await press(tester, 'Update now');
      expect(find.text(title), findsOneWidget, reason: reason.name);
      await sayFourHours(tester);
      expect(find.text('Only on this phone'), findsOneWidget);
    }
  });

  testWidgets('what nobody got in three days is too late', (tester) async {
    await open(tester);
    await sayFourHours(tester);
    page.phone.now = page.phone.now.add(const Duration(days: 3));
    await page.controller.refresh();
    await tester.pumpAndSettle();
    expect(find.text('It came too late'), findsOneWidget);
    expect(find.text('Something still waits here'), findsNothing);
  });

  testWidgets('says nothing for an organisation after too long offline', (
    tester,
  ) async {
    await open(tester);
    page.phone.now = page.phone.now.add(const Duration(days: 5));
    await page.controller.refresh();
    await tester.pumpAndSettle();
    expect(find.text('Say how long'), findsNothing);
    expect(page.controller.mayTell, isFalse);
  });

  testWidgets('a full storage says so, and the choice is not shown', (
    tester,
  ) async {
    await open(tester);
    await page.storage.database.customStatement('''
      CREATE TRIGGER full BEFORE INSERT ON sync_commands
      BEGIN SELECT RAISE(ABORT, 'The storage is full.'); END
    ''');
    await sayFourHours(tester);
    expect(find.text('This phone could not save it'), findsOneWidget);
    expect(find.text('You have not said it yet.'), findsOneWidget);
  });

  testWidgets('says it for every area of the person', (tester) async {
    await open(
      tester,
      before: () async {
        page.phone.server.regions = ['region_bole', 'region_yeka'];
        await (await page.phone.keeper()).renew();
      },
    );
    await sayFourHours(tester);
    expect(page.controller.told.map((command) => command.regionId), {
      'region_bole',
      'region_yeka',
    });
    // The one that came least far counts.
    final [first, _] = page.controller.told;
    page.server.refuses[first.id] = CommandRefusal.notAllowed;
    await press(tester, 'Update now');
    expect(find.text('The server did not take it'), findsOneWidget);
  });

  group('what the person was asked to do', () {
    Future<void> openWithTasks(
      WidgetTester tester, {
      List<String> regions = const [],
    }) => open(
      tester,
      before: () async {
        page.phone.server.regions = regions;
        await (await page.phone.keeper()).renew();
        page.server.pages['org_fire'] = [
          syncPage(
            'one',
            changes: [
              await assigned('acc_abeba', regionId: 'region_bole'),
              await assigned(
                'acc_abeba',
                number: '2',
                content: {'title': 'Bring water'},
              ),
              await assigned(
                'acc_other',
                number: '3',
                content: {'title': 'Not for this person'},
              ),
            ],
          ),
        ];
        await page.sync.updateNow();
      },
    );

    testWidgets('is there, and nobody claims that it can be answered', (
      tester,
    ) async {
      await openWithTasks(tester);
      expect(find.text('Your tasks'), findsOneWidget);
      expect(find.text('Check the bridge'), findsOneWidget);
      expect(find.text('Bole, near the river'), findsNWidgets(2));
      expect(find.text('Bring water'), findsOneWidget);
      expect(find.text('Not for this person'), findsNothing);
      expect(
        find.text(
          'You cannot answer a task in this app yet. Tell your organisation in another way.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('is not there after too long without internet', (tester) async {
      await openWithTasks(tester);
      page.phone.now = page.phone.now.add(const Duration(days: 5));
      await page.controller.refresh();
      await tester.pumpAndSettle();
      expect(find.text('Your tasks'), findsNothing);
    });

    testWidgets('is there only for the areas of the person', (tester) async {
      await openWithTasks(tester, regions: ['region_yeka']);
      expect(find.text('Check the bridge'), findsNothing);
      expect(find.text('Bring water'), findsOneWidget);
    });

    testWidgets('goes when the person signs out', (tester) async {
      await openWithTasks(tester);
      await (await page.phone.keeper()).signOut();
      await page.controller.refresh();
      expect(page.controller.assignments, isEmpty);
    });
  });

  testWidgets('with little data it says that there is more', (tester) async {
    await open(tester, before: () => page.isMetered = true);
    await press(tester, 'Use little');
    expect(page.usesLittleData.value, isTrue);
    page.server.pages['org_fire'] = [syncPage('one', hasMore: true)];
    await press(tester, 'Update now');
    expect(find.text('There is more to fetch'), findsOneWidget);
    await press(tester, 'Update now');
    expect(find.text('Up to date'), findsOneWidget);
  });
}
