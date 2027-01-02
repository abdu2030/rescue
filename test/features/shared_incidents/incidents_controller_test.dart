import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/features/shared_incidents/shared_incidents.dart';
import 'package:rescue/features/synchronisation/synchronisation.dart';

import '../../support/fake_sync.dart';
import '../../support/incidents_page.dart';

void main() {
  const me = IncidentsOnPhone.me;
  const people = IncidentQuestion.peopleAffected;
  late IncidentsOnPhone page;

  Future<void> open({
    String role = 'responder',
    List<String> regions = const [],
  }) async {
    page = await IncidentsOnPhone.open(role: role, regions: regions);
    addTearDown(page.close);
  }

  Future<SubjectChanged> task({
    String? incidentId,
    String? regionId,
    bool isOpen = true,
  }) => assigned(
    me,
    regionId: regionId,
    content: {'incidentId': incidentId ?? testIncident, 'isOpen': isOpen},
  );

  Map<IncidentQuestion, IncidentAnswer> count(
    int value, [
    List<String> seen = const [],
  ]) => {people: IncidentAnswer(value, seen: seen)};

  String message(String number) => 'msg_${number * 32}';

  Map<Object, List<String>> answers() => {
    for (final answer in page.incident!.picture.answersTo(people))
      answer.value: [for (final said in answer.by) said.content.accountId],
  };

  Future<IncidentChange> lastSaid() async => IncidentChange.read(
    (await page.storage.stock.waiting(me)).last.message.payload,
  )!;

  group('who sees an emergency', () {
    test(
      'everybody who has a task for it, also before anybody spoke',
      () async {
        await open();
        await page.fetch([await task()]);
        expect(page.incident!.picture.changes, isEmpty);
        expect(page.incident!.task!.title, 'Check the bridge');
        expect(page.controller.incidents, hasLength(1));
        expect(page.incident!.mayDecide, isFalse);
      },
    );

    test('nobody without one, except for those who lead', () async {
      for (final (role, sees) in [
        ('volunteer', false),
        ('responder', false),
        ('coordinator', true),
        ('administrator', true),
      ]) {
        await open(role: role);
        await page.fetch([await said('acc_dawit', '1', answers: count(5))]);
        expect(page.incident != null, sees, reason: role);
        expect(page.controller.incidents, hasLength(sees ? 1 : 0));
        expect(page.controller.leads, sees);
      }
    });

    test('nobody after the task is over', () async {
      await open();
      await page.fetch([await task()]);
      await page.fetch([await task(isOpen: false)]);
      expect(page.incident, isNull);
    });

    test('only those who lead its area', () async {
      for (final (regionId, sees) in [
        (null, true),
        ('region_bole', true),
        ('region_arada', false),
      ]) {
        await open(role: 'coordinator', regions: ['region_bole']);
        await page.fetch([
          await said('acc_dawit', '1', regionId: regionId, answers: count(5)),
        ]);
        expect(page.incident != null, sees, reason: regionId);
      }
    });

    test('nobody through a task for an area that they lost', () async {
      for (final (regionId, sees) in [
        (null, true),
        ('region_bole', true),
        ('region_arada', false),
      ]) {
        await open(regions: ['region_bole']);
        await page.fetch([await task(regionId: regionId)]);
        expect(page.incident != null, sees, reason: regionId);
      }
    });

    test('nobody after four days without internet', () async {
      await open();
      await page.fetch([await task()]);
      page.phone.now = page.phone.now.add(const Duration(days: 4));
      expect(page.controller.maySee, isFalse);
      expect(page.incident, isNull);
      expect(page.controller.incidents, isEmpty);
    });

    test('and how many were sent there, as far as they may know', () async {
      for (final (role, sent) in [('coordinator', 2), ('responder', 1)]) {
        await open(role: role);
        Future<SubjectChanged> send(
          String assigneeId,
          String number, {
          bool isOpen = true,
        }) => assigned(
          assigneeId,
          number: number,
          content: {'incidentId': testIncident, 'isOpen': isOpen},
        );
        await page.fetch([
          if (role == 'responder') await send(me, '1'),
          await send('acc_dawit', '2'),
          // Two tasks for one person.
          await send('acc_dawit', '3'),
          await send('acc_sara', '4'),
          await send('acc_gone', '6', isOpen: false),
          await said('acc_dawit', '5', answers: count(5)),
        ]);
        expect(page.incident!.sentPeople, sent, reason: role);
        // The task of somebody else is not their own.
        expect(page.incident!.task != null, role == 'responder');
      }
    });

    test('nobody of another organisation', () async {
      await open();
      await page.fetch([await task()]);
      expect(page.controller.incident('org_water', testIncident), isNull);
    });

    test('those with an open question first, then the latest', () async {
      await open(role: 'coordinator');
      String incident(int number) => 'inc_${'$number' * 32}';
      DateTime hour(int hour) => DateTime.utc(2026, 8, 5, hour);
      await page.fetch([
        await said(
          'acc_dawit',
          '1',
          incidentId: incident(1),
          answers: count(1),
          writtenAt: hour(3),
        ),
        await said(
          'acc_sara',
          '2',
          incidentId: incident(1),
          answers: count(2),
          writtenAt: hour(3),
        ),
        await said(
          'acc_dawit',
          '3',
          incidentId: incident(2),
          answers: count(1),
          writtenAt: hour(4),
        ),
        await said(
          'acc_dawit',
          '4',
          incidentId: incident(3),
          answers: count(1),
          writtenAt: hour(5),
        ),
      ]);
      expect(
        [for (final it in page.controller.incidents) it.id],
        [incident(1), incident(3), incident(2)],
      );
    });
  });

  group('without internet', () {
    test('two people who answer different things lose nothing', () async {
      await open();
      await page.fetch([await task()]);
      await page.controller.say(
        page.incident!,
        answers: {IncidentQuestion.urgency: 'high'},
        note: 'Water on the road',
      );
      await page.fetch([
        await said('acc_dawit', '1', answers: count(5), note: 'A wall fell'),
      ]);

      final picture = page.incident!.picture;
      expect(picture.known(people), 5);
      expect(picture.known(IncidentQuestion.urgency), 'high');
      expect(picture.openQuestions, isEmpty);
      expect(
        picture.changes.map((said) => said.content.note),
        unorderedEquals(['Water on the road', 'A wall fell']),
      );
    });

    test('two different answers to one question both stay', () async {
      await open();
      await page.fetch([await task()]);
      await page.controller.say(page.incident!, answers: {people: 3});
      await page.fetch([await said('acc_dawit', '1', answers: count(5))]);

      expect(answers(), {
        3: [me],
        5: ['acc_dawit'],
      });
      expect(page.incident!.picture.openQuestions, [people]);
    });
  });

  group('a new answer', () {
    test('replaces what the person had seen', () async {
      await open();
      await page.fetch([
        await task(),
        await said('acc_dawit', '1', answers: count(5)),
      ]);
      await page.controller.say(page.incident!, answers: {people: 7});
      expect((await lastSaid()).answers[people]!.seen, [message('1')]);
      expect(answers(), {
        7: [me],
      });
    });

    test('does not replace what arrived while the page was open', () async {
      await open();
      await page.fetch([await task()]);
      final before = page.incident!;
      await page.fetch([await said('acc_dawit', '1', answers: count(5))]);
      await page.controller.say(before, answers: {people: 7});

      expect((await lastSaid()).answers[people]!.seen, isEmpty);
      expect(answers(), hasLength(2));
    });

    test('of a member decides nothing', () async {
      await open();
      await page.fetch([
        await task(),
        await said('acc_dawit', '1', answers: count(5)),
        await said('acc_sara', '2', answers: count(3)),
      ]);
      await page.controller.say(page.incident!, answers: {people: 5});

      expect((await lastSaid()).isDecision, isFalse);
      expect(answers(), {
        5: ['acc_dawit', me],
        3: ['acc_sara'],
      });
    });

    test('of a coordinator decides, and the others stay readable', () async {
      await open(role: 'coordinator');
      await page.fetch([
        await said('acc_dawit', '1', answers: count(5)),
        await said('acc_sara', '2', answers: count(3)),
      ]);
      await page.controller.say(page.incident!, answers: {people: 5});

      final decision = await lastSaid();
      expect(decision.isDecision, isTrue);
      expect(
        decision.answers[people]!.seen,
        unorderedEquals([message('1'), message('2')]),
      );
      expect(answers(), {
        5: [me],
      });
      expect(page.incident!.picture.changes, hasLength(3));

      // It is a decision only when there was something to decide.
      await page.controller.say(page.incident!, answers: {people: 6});
      expect((await lastSaid()).isDecision, isFalse);
      await page.controller.say(page.incident!, note: 'Go in from the north');
      expect((await lastSaid()).isDecision, isFalse);
    });

    test('comes back when the server refuses the one after it', () async {
      await open();
      await page.fetch([
        await task(),
        await said('acc_dawit', '1', answers: count(5)),
      ]);
      await page.controller.say(page.incident!, answers: {people: 7});
      expect(page.controller.hasRefused(page.incident!), isFalse);
      final id = (await page.storage.stock.waiting(me)).single.id;
      await page.storage.stock.keepResults([
        CommandRefused(id, CommandRefusal.notAllowed),
      ]);
      await page.controller.refresh();

      expect(answers(), {
        5: ['acc_dawit'],
      });
      expect(page.controller.hasRefused(page.incident!), isTrue);
    });
  });

  test(
    'is for an area of the person, and best for the one of the emergency',
    () async {
      for (final (regions, area, expected) in [
        (const <String>[], 'region_bole', null),
        (['region_arada', 'region_bole'], 'region_bole', 'region_bole'),
        (['region_arada', 'region_bole'], null, 'region_arada'),
        // Somebody for everywhere sent them to another area.
        (['region_arada'], 'region_bole', 'region_arada'),
      ]) {
        await open(regions: regions);
        await page.fetch([
          await task(),
          await said('acc_dawit', '1', regionId: area, answers: count(5)),
        ]);
        await page.controller.say(page.incident!, note: 'I am here');
        final command = (await page.storage.stock.told(me)).single;
        expect(command.regionId, expected);
      }
    },
  );

  test('somebody who signs out sees nothing', () async {
    await open();
    await page.fetch([await task()]);
    await (await page.phone.keeper()).signOut();
    await page.controller.refresh();
    expect(page.controller.incidents, isEmpty);
    expect(page.incident, isNull);
  });
}
