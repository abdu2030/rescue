import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/protocol/compact_form.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/security/envelope_signing.dart';
import 'package:rescue/features/shared_incidents/shared_incidents.dart';
import 'package:rescue/features/synchronisation/synchronisation.dart';

import '../../support/fake_sync.dart';

void main() {
  const me = SyncStockOnPhone.accountId;
  const day = Duration(days: 1);
  late DateTime now;
  late SyncStockOnPhone phone;
  late StoredSyncStock stock;

  setUp(() {
    now = DateTime.utc(2026, 8, 5, 12);
    phone = SyncStockOnPhone(() => now);
    stock = phone.stock;
  });
  tearDown(() => phone.database.close());

  Map<String, Object?> hashOf(Object payload) =>
      payloadHashJson(payloadHashOf(payload));
  Future<List<String>> waiting() async => [
    for (final command in await stock.waiting(me)) command.id,
  ];
  Future<ToldCommand> last() async => (await stock.told(me)).first;

  group('what the person says', () {
    test('is signed as the server expects it', () async {
      await phone.say(regionId: 'region_bole');
      final command = (await stock.waiting(me)).single;
      final (:envelope, :payload) = command.message;

      expect(envelope.payloadType, 'member.availability.changed.v1');
      expect(payload, {'accountId': me, 'availableMinutes': 240});
      expect(envelope.matchesPayload(payload), isTrue);
      expect(envelope.hasRightAudience, isTrue);
      expect(envelope.content['audience'], {
        'type': 'organisation',
        'organisationId': 'org_fire',
        'regionId': 'region_bole',
      });
      expect(envelope.expiresAt.difference(envelope.createdAt), day * 3);
      expect(envelope.content['hopLimit'], 0);
      expect(envelope.content['exercise'], isTrue);
      expect(await hasValidSignature(envelope), isTrue);
      expect(command.leavesAt, now);
    });

    test('is there with all its areas or not at all', () async {
      NewCommand about(String organisationId) => NewCommand.availability(
        accountId: me,
        organisationId: organisationId,
        lasts: const Duration(hours: 4),
      );
      await phone.database.customStatement('''
        CREATE TRIGGER full BEFORE INSERT ON sync_commands
        WHEN NEW.organisation_id = 'org_2'
        BEGIN SELECT RAISE(ABORT, 'The storage is full.'); END
      ''');
      await expectLater(
        stock.write([about('org_1'), about('org_2')]),
        throwsA(anything),
      );
      expect(await waiting(), isEmpty);
    });

    test('replaces what nobody has yet, about the same', () async {
      final water = await phone.say(organisationId: 'org_water');
      await phone.say();
      final second = await phone.say(lasts: Duration.zero);
      expect(await waiting(), [water, second]);

      // The server may have this one. The later one counts there.
      await stock.haveLeft([second]);
      final third = await phone.say();
      expect(await waiting(), [water, second, third]);
      expect((await stock.told(me)).map((command) => command.id), [
        third,
        water,
      ]);
    });

    test('does not hide what the server has', () async {
      final first = await phone.say();
      await stock.haveLeft([first]);
      await stock.keepResults([CommandAccepted(first, now)]);
      final second = await phone.say(lasts: Duration.zero);
      expect((await last()).id, second);
      await stock.takeBack(second);
      expect((await last()).id, first);
    });

    test('belongs to one person', () async {
      await phone.say(accountId: 'acc_other');
      expect(await waiting(), isEmpty);
      expect(await stock.told(me), isEmpty);
    });

    test('can be taken back until it leaves', () async {
      final id = await phone.say();
      expect(await stock.takeBack(id), isTrue);
      expect(await waiting(), isEmpty);

      final other = await phone.say();
      await stock.haveLeft([other]);
      expect(await stock.takeBack(other), isFalse);
      expect(await waiting(), [other]);
    });

    test('tells when there is something to send', () async {
      var changes = 0;
      final listening = stock.changes.listen((_) => changes++);
      await phone.say();
      await pumpEventQueue();
      expect(changes, greaterThan(0));
      await listening.cancel();
    });
  });

  group('the answer of the server', () {
    final at = DateTime.utc(2026, 8, 5, 12, 1);

    test('is kept', () async {
      final id = await phone.say();
      await stock.haveLeft([id]);
      expect((await last()).state, CommandState.queued);
      await stock.keepResults([CommandAccepted(id, at)]);

      final command = await last();
      expect((command.state, command.receivedAt), (CommandState.received, at));
      expect(await waiting(), isEmpty);
    });

    test('a refusal is for good, except one that may change', () async {
      final ids = {
        for (final reason in CommandRefusal.values)
          reason: await phone.say(organisationId: reason.name),
      };
      await stock.keepResults([
        for (final MapEntry(key: reason, value: id) in ids.entries)
          CommandRefused(id, reason),
      ]);

      final told = {
        for (final command in await stock.told(me)) command.id: command,
      };
      for (final MapEntry(key: reason, value: id) in ids.entries) {
        expect(told[id]!.refusal, reason);
        expect(
          told[id]!.state,
          reason == CommandRefusal.notKnown
              ? CommandState.queued
              : CommandState.refused,
        );
      }
      final left = (await stock.waiting(me)).single;
      expect(left.id, ids[CommandRefusal.notKnown]);
      expect(left.leavesAt, now.add(day));
    });

    test('does not change what was settled before', () async {
      final id = await phone.say();
      await stock.keepResults([CommandAccepted(id, at)]);
      await stock.keepResults([CommandRefused(id, CommandRefusal.tooOld)]);
      await stock.putOff(id);
      final command = await last();
      expect((command.state, command.refusal), (CommandState.received, null));
    });
  });

  test('a clock that was set back does not hold up anything', () async {
    final id = await phone.say();
    await stock.putOff(id);
    expect((await stock.waiting(me)).single.leavesAt, now.add(day));
    now = now.subtract(day * 30);
    expect((await stock.waiting(me)).single.leavesAt, now);
    // And it does not go round and round.
    await stock.putOff(id);
    expect((await stock.waiting(me)).single.leavesAt, now.add(day));
  });

  test('a clock that is ahead for a moment deletes nothing', () async {
    await phone.say();
    final real = now;
    now = now.add(day * 400);
    await stock.keepOnly(me, ['org_fire'], serverTime: real);
    expect(await waiting(), isEmpty);
    now = real;
    expect(await waiting(), hasLength(1));
    await stock.keepOnly(me, ['org_fire'], serverTime: real.add(day * 11));
    expect(await stock.told(me), isEmpty);
  });

  group('written while the clock was wrong by years:', () {
    setUp(() => now = DateTime.utc(1970));

    Future<ToldCommand> afterCorrection() async {
      now = DateTime.utc(2026, 8, 5, 12);
      await stock.keepOnly(me, ['org_fire']);
      return last();
    }

    test('what somebody saw at an emergency goes out', () async {
      await stock.write([
        NewCommand.incidentChange(
          IncidentChange(
            accountId: me,
            incidentId: testIncident,
            answers: const {},
            note: 'Water on the road',
          ),
          organisationId: 'org_fire',
        ),
      ]);
      await stock.keepOnly(me, ['org_fire']);
      now = DateTime.utc(1970, 1, 9);
      expect(await waiting(), hasLength(1));
      final told = await afterCorrection();
      expect(told.isTooOld(now), isFalse);
      expect(await waiting(), hasLength(1));
      now = now.add(day * 3);
      expect(await waiting(), isEmpty);
    });

    test(
      'whether somebody can help does not, and the person sees it',
      () async {
        await phone.say();
        expect(await waiting(), hasLength(1));
        final told = await afterCorrection();
        expect(told.isTooOld(now), isTrue);
        expect(await waiting(), isEmpty);
      },
    );
  });

  test('nothing leaves that the server would not take any more', () async {
    await phone.say();
    now = now.add(day * 3);
    expect(await waiting(), isEmpty);
    final command = await last();
    expect(command.isTooOld(now), isTrue);

    // The person can still read it for some days.
    now = now.add(day * 6);
    await stock.keepOnly(me, const []);
    expect(await stock.told(me), hasLength(1));
    now = now.add(day * 2);
    await stock.keepOnly(me, const []);
    expect(await stock.told(me), isEmpty);
  });

  group('what somebody was asked to do', () {
    Future<void> keep(List<SyncChange> changes, {String? after}) =>
        stock.keepPage(
          syncPage(after == null ? 'one' : 'two', changes: changes),
          accountId: me,
          organisationId: 'org_fire',
          after: after,
        );

    test('is read from what the coordinator signed', () async {
      await keep([
        await assigned(me, regionId: 'region_bole'),
        await assigned(
          me,
          number: '2',
          writtenAt: DateTime.utc(2026, 8, 5, 9),
          content: {'title': 'Bring water'},
        ),
      ]);
      final [newest, task] = await stock.assignments(me);
      expect(newest.title, 'Bring water');
      expect(
        (task.title, task.place, task.regionId),
        ('Check the bridge', 'Bole, near the river', 'region_bole'),
      );
      expect(task.writtenAt, DateTime.utc(2026, 8, 5, 8));
      expect(task.organisationId, 'org_fire');
    });

    test('goes when it is over', () async {
      await keep([await assigned(me), await assigned(me, number: '2')]);
      await keep(after: 'one', [
        await assigned(me, content: {'isOpen': false}),
        SubjectRemoved((await assigned(me, number: '2')).subject),
      ]);
      expect(await stock.assignments(me), isEmpty);
    });

    test('is not shown when something is wrong with it', () async {
      final good = await assigned(me);
      final (:envelope, :payload) = decodeCompact(
        base64Url.decode(base64Url.normalize(good.message)),
      );
      final changed = encodeCompact((
        envelope: MessageEnvelope(
          content: {...envelope.content, 'hopLimit': 1},
          signature: envelope.signature,
        ),
        payload: payload,
      ));
      for (final (reason, wrong) in [
        ('for somebody else', await assigned('acc_other')),
        (
          'of another organisation',
          await assigned(me, organisationId: 'org_b'),
        ),
        (
          'written by somebody else',
          SubjectChanged(
            good.subject,
            accountId: 'acc_other',
            writtenAt: good.writtenAt,
            message: good.message,
          ),
        ),
        (
          'another kind',
          await assigned(
            me,
            changes: {'payloadType': PayloadType.availabilityChanged},
          ),
        ),
        (
          'other content',
          await assigned(
            me,
            changes: {
              'payloadHash': hashOf(const {'title': 'Go home'}),
            },
          ),
        ),
        (
          'signed before it was changed',
          SubjectChanged(
            good.subject,
            accountId: good.accountId,
            writtenAt: good.writtenAt,
            message: base64Url.encode(changed).replaceAll('=', ''),
          ),
        ),
        ('no title', await assigned(me, content: {'title': null})),
        (
          'nonsense',
          SubjectChanged(
            good.subject,
            accountId: good.accountId,
            writtenAt: good.writtenAt,
            message: 'bm9uc2Vuc2U',
          ),
        ),
      ]) {
        await phone.database.customStatement('DELETE FROM sync_cursors');
        await phone.database.customStatement('DELETE FROM sync_subjects');
        await keep([wrong]);
        expect(await stock.assignments(me), isEmpty, reason: reason);
      }
    });
  });

  group('what was said about an emergency', () {
    const people = IncidentQuestion.peopleAffected;
    Future<void> keep(List<SyncChange> changes, {String? after}) =>
        stock.keepPage(
          syncPage(after == null ? 'one' : 'two', changes: changes),
          accountId: me,
          organisationId: 'org_fire',
          after: after,
        );
    Future<String> say({String? note, int count = 3}) async {
      await stock.write([
        NewCommand.incidentChange(
          IncidentChange(
            accountId: me,
            incidentId: testIncident,
            answers: {people: IncidentAnswer(count)},
            note: note,
          ),
          organisationId: 'org_fire',
          regionId: 'region_bole',
        ),
      ]);
      return (await stock.waiting(me)).last.id;
    }

    test('is signed as the server expects it', () async {
      await say(note: 'The bridge is closed.');
      final (:envelope, :payload) = (await stock.waiting(me)).single.message;

      expect(envelope.payloadType, 'incident.changed.v1');
      expect(envelope.content['trustLevel'], 2);
      expect(envelope.hasRightAudience, isTrue);
      expect(payload, {
        'accountId': me,
        'incidentId': testIncident,
        'changes': {
          'peopleAffected': {'value': 3, 'seen': <String>[]},
        },
        'note': 'The bridge is closed.',
      });
      expect(envelope.matchesPayload(payload), isTrue);
      expect(await hasValidSignature(envelope), isTrue);
    });

    test('never takes the place of something else', () async {
      final ids = [await say(), await say(count: 4)];
      await phone.say();
      expect(await waiting(), hasLength(3));
      expect(
        (await stock.told(me)).map((command) => command.id),
        containsAll(ids),
      );
      expect(
        (await stock.incidentChanges(me)).map((said) => said.id),
        unorderedEquals(ids),
      );
    });

    test('is there once, with what the server knows about it', () async {
      await keep([
        await said(
          'acc_dawit',
          '1',
          answers: {people: const IncidentAnswer(5)},
          regionId: 'region_bole',
        ),
      ]);
      final own = await say();
      Future<Map<String, (int, String?, bool)>> all() async => {
        for (final said in await stock.incidentChanges(me))
          said.id: (
            said.content.answers[people]!.value as int,
            said.regionId,
            said.isConfirmed,
          ),
      };
      final ofDawit = 'msg_${'1' * 32}';
      expect(await all(), {
        ofDawit: (5, 'region_bole', true),
        own: (3, null, false),
      });

      await stock.haveLeft([own]);
      await stock.keepResults([CommandAccepted(own, now)]);
      expect((await all())[own], (3, null, true));

      // Then the server passes on the same message.
      final message = (await phone.row(own));
      await keep(after: 'one', [
        SubjectChanged(
          'incident/$testIncident/$own/region_bole',
          accountId: me,
          writtenAt: now.subtract(day),
          message: base64Url
              .encode(
                encodeCompact((
                  envelope: MessageEnvelope.fromJson(
                    jsonDecode(message['envelope_json']! as String)
                        as Map<String, Object?>,
                  ),
                  payload: jsonDecode(message['payload_json']! as String),
                )),
              )
              .replaceAll('=', ''),
        ),
      ]);
      expect((await all())[own], (3, 'region_bole', true));
      expect(
        (await stock.incidentChanges(
          me,
        )).firstWhere((said) => said.id == own).writtenAt,
        now.subtract(day),
      );
    });

    test(
      'does not count when the server refused it or it is too old',
      () async {
        final refused = await say();
        await say(count: 4);
        await stock.keepResults([
          CommandRefused(refused, CommandRefusal.notAllowed),
        ]);
        expect(await stock.incidentChanges(me), hasLength(1));

        now = now.add(day * 3);
        expect(await stock.incidentChanges(me), isEmpty);
        // The person can still see what became of them.
        expect(await stock.told(me), hasLength(2));
      },
    );

    test('of somebody else who used this phone does not count', () async {
      await say();
      expect(await stock.incidentChanges('acc_other'), isEmpty);
    });

    test('does not count when something is wrong with it', () async {
      final answers = {people: const IncidentAnswer(5)};
      final good = await said('acc_dawit', '1', answers: answers);
      SubjectChanged as(String subject, {String accountId = 'acc_dawit'}) =>
          SubjectChanged(
            subject,
            accountId: accountId,
            writtenAt: good.writtenAt,
            message: good.message,
          );
      for (final (reason, change, count) in [
        ('nothing', good, 1),
        ('another writer', as(good.subject, accountId: 'acc_sara'), 0),
        ('another number', as(good.subject.replaceAll('1', '2')), 0),
        (
          'another emergency',
          as('incident/inc_${'6' * 32}/msg_${'1' * 32}'),
          0,
        ),
        ('no emergency', as('incident/${'1' * 32}'), 0),
        (
          'another organisation',
          await said(
            'acc_dawit',
            '1',
            answers: answers,
            organisationId: 'org_water',
          ),
          0,
        ),
        (
          'another kind',
          await said(
            'acc_dawit',
            '1',
            answers: answers,
            changes: {'payloadType': PayloadType.assignmentChanged},
          ),
          0,
        ),
        (
          'another content than signed',
          await said(
            'acc_dawit',
            '1',
            answers: answers,
            changes: {
              'payloadHash': hashOf(const {'a': 1}),
            },
          ),
          0,
        ),
        (
          'an unknown question',
          await said(
            'acc_dawit',
            '1',
            content: {
              'changes': {
                'weather': {'value': 1, 'seen': <String>[]},
              },
            },
          ),
          0,
        ),
      ]) {
        await phone.database.customStatement('DELETE FROM sync_cursors');
        await phone.database.customStatement('DELETE FROM sync_subjects');
        await keep([change]);
        expect(
          await stock.incidentChanges(me),
          hasLength(count),
          reason: reason,
        );
      }
    });
  });

  group('what is new', () {
    Future<void> keep(
      SyncPage page, {
      String? after,
      String accountId = me,
      String organisationId = 'org_fire',
    }) => stock.keepPage(
      page,
      accountId: accountId,
      organisationId: organisationId,
      after: after,
    );

    test('is stored together with the bookmark', () async {
      await keep(
        syncPage('one', changes: [subject('a'), subject('b')], hasMore: true),
      );
      final mark = (await stock.bookmark(me, 'org_fire'))!;
      expect(
        (mark.cursor, mark.isComplete, mark.fetchedAt.toUtc()),
        ('one', false, now),
      );

      await phone.database.customStatement('''
        CREATE TRIGGER full BEFORE INSERT ON sync_subjects
        WHEN NEW.subject = 'd'
        BEGIN SELECT RAISE(ABORT, 'The storage is full.'); END
      ''');
      await expectLater(
        keep(
          syncPage('two', changes: [subject('c'), subject('d')]),
          after: 'one',
        ),
        throwsA(anything),
      );
      expect((await phone.subjects()).keys, ['a', 'b']);
      expect((await stock.bookmark(me, 'org_fire'))!.cursor, 'one');
    });

    test('replaces or removes what was there', () async {
      await keep(syncPage('one', changes: [subject('a'), subject('b')]));
      await keep(
        syncPage(
          'two',
          changes: [
            subject('a', message: 'bmV3'),
            const SubjectRemoved('b'),
            const SubjectRemoved('never there'),
          ],
        ),
        after: 'one',
      );
      expect(await phone.subjects(), {'a': 'bmV3'});
      expect((await stock.bookmark(me, 'org_fire'))!.isComplete, isTrue);
    });

    test('a late answer changes nothing', () async {
      await keep(syncPage('one', changes: [subject('a')]));
      await keep(syncPage('two', changes: [subject('b')]), after: 'one');
      await keep(syncPage('late', changes: [subject('c')]), after: 'one');
      await keep(syncPage('first', changes: [subject('d')]));
      expect((await phone.subjects()).keys, ['a', 'b']);
      expect((await stock.bookmark(me, 'org_fire'))!.cursor, 'two');
    });

    test('from the start again: the old stays until all is there', () async {
      await keep(
        syncPage('one', changes: [subject('a'), subject('b'), subject('c')]),
      );
      await keep(
        syncPage(
          'again 1',
          changes: [subject('a')],
          startsAgain: true,
          hasMore: true,
        ),
        after: 'one',
      );
      expect((await phone.subjects()).keys, ['a', 'b', 'c']);
      await keep(
        syncPage('again 2', changes: [subject('b')]),
        after: 'again 1',
      );
      expect((await phone.subjects()).keys, ['a', 'b']);

      // Later pages delete nothing by themselves.
      await keep(syncPage('more', changes: [subject('d')]), after: 'again 2');
      expect((await phone.subjects()).keys, ['a', 'b', 'd']);
    });

    test('does not belong to the next person', () async {
      await keep(syncPage('one', changes: [subject('a')]));
      expect(await stock.bookmark('acc_other', 'org_fire'), isNull);
      await stock.keepOnly('acc_other', ['org_fire']);
      expect(await phone.subjects(), isEmpty);
      expect(await stock.bookmark(me, 'org_fire'), isNull);
    });

    test('goes with the organisation', () async {
      for (final id in ['org_fire', 'org_water']) {
        await keep(
          syncPage('one', changes: [subject('a')]),
          organisationId: id,
        );
      }
      await phone.say(organisationId: 'org_water');
      await stock.keepOnly(me, ['org_fire']);
      expect(await phone.subjects(), isNotEmpty);
      expect(await phone.subjects('org_water'), isEmpty);
      expect(await stock.bookmark(me, 'org_water'), isNull);
      // The server decides what becomes of it.
      expect(await waiting(), hasLength(1));

      await stock.keepOnly(null, const []);
      expect(await phone.subjects(), isEmpty);
      expect(await waiting(), hasLength(1));
      await stock.forgetAll();
      expect(await stock.told(me), isEmpty);
    });
  });
}
