import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/protocol/compact_form.dart';
import 'package:rescue/core/protocol/incident_payload.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/security/server_keys.dart';
import 'package:rescue/features/alerts/alerts.dart';
import 'package:rescue/features/public_records/domain/record_contents.dart';
import 'package:rescue/features/public_records/public_records.dart';

import '../../support/fake_records.dart';

/// What a phone checks, see `docs/protocol/public-records-v1.md`.
void main() {
  const alert = PayloadType.publicAlertIssued;
  const numbers = PayloadType.emergencyNumbers;
  const dropPoint = PayloadType.dropPoint;
  const download = PayloadType.download;
  final writer = RecordWriter.builtIn;
  late ServerKeys keys;

  setUp(() async => keys = ServerKeys(await writer.id));

  Future<RecordsPage> read(Object? json, {String? after}) =>
      RecordsPage.read(json, keys: keys, isExercise: true, after: after);

  /// What the phone makes of one record.
  Future<RecordChange> readRecord(
    String message, {
    String subject = 'alert/alert_a',
  }) async => (await read(
    await writer.answer([
      {'subject': subject, 'message': message},
    ]),
  )).changes.single;

  group('the example of both sides', () {
    test('is read completely', () async {
      final page = await read(recordsFixture['answer']);
      final records = (recordsFixture['records']! as List).cast<Map>();

      expect((page.startsAgain, page.hasMore), (true, false));
      expect(page.serverKeys, isNull);
      expect(
        page.changes.whereType<RecordPublished>().map((it) => it.subject),
        records.map((it) => it['subject']),
      );
      final last = page.changes.last;
      expect(last, isA<RecordRemoved>());
      expect(last.subject, 'alert/alert_mistake');
    });

    test('counts also from the next server, once it is named', () async {
      final json = recordsFixture['answerOfSecond']! as Map<String, Object?>;
      final page = await read(json);
      expect(page.serverKeys!.named.ids, {await RecordWriter.second.id});
      expect(page.changes.whereType<RecordNotRead>(), isEmpty);

      await expectLater(
        read({...json}..remove('serverKeys')),
        throwsFormatException,
      );
    });

    test('has the words that an alert may say', () {
      final words = recordsFixture['alertWords']! as Map;
      List<String> names(List<Enum> values) => [
        for (final value in values) value.name,
      ];
      expect(words, {
        'category': names(IncidentType.values),
        'source': ['authority', 'organisation'],
        'urgency': names(AlertUrgency.values),
        'severity': names(AlertSeverity.values),
        'certainty': names(AlertCertainty.values),
      });
      for (final MapEntry(:key, :value) in words.entries) {
        for (final word in value as List) {
          final content = {
            ...RecordWriter.exampleOf(alert),
            key as String: word,
          };
          expect(recordSubject(alert, content), isNotNull, reason: '$word');
        }
      }
    });
  });

  group('an answer', () {
    test('counts only when it is for this question', () async {
      final json = await writer.answer([], fields: {'after': 'one'});
      expect((await read(json, after: 'one')).cursor, 'one');
      await expectLater(read(json), throwsFormatException);
      await expectLater(read(json, after: 'two'), throwsFormatException);
    });

    test('counts only from a server that this phone believes', () async {
      final json = await writer.answer([]);
      await expectLater(
        read(await RecordWriter.stranger.answer([])),
        throwsFormatException,
      );
      for (final wrong in <Object?>[
        null,
        '<html>',
        {...json}..remove('signature'),
        {
          ...json,
          'answer': {...json['answer']! as Map, 'cursor': 'two'},
        },
        await writer.answer([], fields: {'type': 'sync.pull.answer.v1'}),
        await writer.answer([], fields: {'hasMore': null}),
        await writer.answer([
          {'subject': 'alert/a'},
        ]),
      ]) {
        await expectLater(read(wrong), throwsFormatException);
      }
    });
  });

  group('another server key', () {
    test('counts only when the built-in server named it', () async {
      final second = RecordWriter.second;
      final own = await second.keys([await second.id]);
      await expectLater(
        read(await second.answer([], serverKeys: own)),
        throwsFormatException,
      );
      final disguised = await writer.record(PayloadType.deviceRevoked, {
        'serverIds': [await second.id],
      });
      await expectLater(
        read(await second.answer([], serverKeys: disguised)),
        throwsFormatException,
      );
      final named = await writer.keys([await second.id]);
      final page = await read(await second.answer([], serverKeys: named));
      expect(page.serverKeys!.message, named);
    });

    test('cannot name a third one', () async {
      final (second, third) = (RecordWriter.second, RecordWriter.stranger);
      keys.learn((ids: {await second.id}, at: DateTime.utc(2026, 8)));
      final more = await second.keys([await second.id, await third.id]);

      final page = await read(await second.answer([], serverKeys: more));
      expect(page.serverKeys, isNull);
      await expectLater(
        read(await third.answer([], serverKeys: more)),
        throwsFormatException,
      );
    });

    test('that was taken back does not come back', () async {
      final second = RecordWriter.second;
      final old = await writer.keys([
        await second.id,
      ], createdAt: DateTime.utc(2026, 8));
      keys.learn((ids: const {}, at: DateTime.utc(2026, 8, 2)));

      await expectLater(
        read(await second.answer([], serverKeys: old)),
        throwsFormatException,
      );
      expect(keys.believes(await second.id), isFalse);
      expect(keys.believes(await writer.id), isTrue);
      expect(keys.believes(null), isFalse);
    });

    test('is one of at most four, each named once', () {
      String id(int digit) => 'dev_${'$digit' * 24}';
      final example = recordsFixture['serverKeys']! as Map<String, Object?>;
      NamedServers? named(List<Object?> ids) => ServerKeys.namedIn((
        envelope: MessageEnvelope.fromJson(
          example['envelope']! as Map<String, Object?>,
        ),
        payload: {'serverIds': ids},
      ));
      expect(named([])!.ids, isEmpty);
      expect(named([1, 2, 3, 4].map(id).toList())!.ids, hasLength(4));
      expect(named([1, 2, 3, 4, 5].map(id).toList()), isNull);
      expect(named([id(1), id(1)]), isNull);
      expect(named(['org_fire']), isNull);
      expect(named([1]), isNull);
    });
  });

  group('a record', () {
    test('is open and for everybody', () async {
      const id = 'dev_0123456789abcdef01234567';
      Future<RecordChange> blocked(Map<String, Object?> changes) async =>
          readRecord(
            await writer.record(PayloadType.deviceRevoked, {
              'deviceId': id,
            }, changes: changes),
            subject: 'device/$id',
          );
      expect(await blocked(const {}), isA<RecordPublished>());
      expect(
        await blocked({
          'audience': {'type': 'organisation', 'organisationId': 'org_a'},
        }),
        isA<RecordNotRead>(),
      );
      expect(
        await blocked({
          'encryption': {'mode': 'unsealed'},
        }),
        isA<RecordNotRead>(),
      );
    });

    test('that is good says what it is', () async {
      final change = await readRecord(await writer.alert('alert_a'));
      expect((change as RecordPublished).payloadType, alert);
    });

    test('that is not good does not hold up the others', () async {
      final good = await writer.alert('alert_b');
      final page = await read(
        await writer.answer([
          {'subject': 'alert/alert_a', 'message': 'bm9uc2Vuc2U'},
          {'subject': 'alert/alert_b', 'message': good},
        ]),
      );
      expect(page.changes.first, isA<RecordNotRead>());
      expect(page.changes.last, isA<RecordPublished>());
    });

    test('must be exactly what the server may write', () async {
      final content = {...RecordWriter.exampleOf(alert), 'alertId': 'alert_a'};
      final broken = decodeText(await writer.alert('alert_a'));
      for (final (reason, message) in [
        ('a stranger', await RecordWriter.stranger.alert('alert_a')),
        ('another alert', await writer.alert('alert_b')),
        ('real use', await writer.record(alert, content, isExercise: false)),
        (
          'no official level',
          await writer.record(alert, content, changes: {'trustLevel': 3}),
        ),
        (
          'not for everybody',
          await writer.record(
            alert,
            content,
            changes: {
              'audience': {'type': 'organisation', 'organisationId': 'org_a'},
              'encryption': {'mode': 'unsealed'},
            },
          ),
        ),
        (
          'another region',
          await writer.record(
            alert,
            content,
            changes: {
              'audience': {'type': 'public', 'regionId': 'region_other'},
            },
          ),
        ),
        (
          'changed content',
          RecordWriter.textOf((
            envelope: broken.envelope,
            payload: {
              ...broken.payload as Map<String, Object?>,
              'headline': 'All is well',
            },
          )),
        ),
        (
          'signed before it was changed',
          RecordWriter.textOf((
            envelope: MessageEnvelope(
              content: {...broken.envelope.content, 'hopLimit': 3},
              signature: broken.envelope.signature,
            ),
            payload: broken.payload,
          )),
        ),
        (
          'a later kind',
          await writer.record('public.alert.issued.v2', content),
        ),
        (
          'keys in the list',
          await writer.keys([await RecordWriter.stranger.id]),
        ),
        ('no text', '%%%'),
      ]) {
        expect(await readRecord(message), isA<RecordNotRead>(), reason: reason);
      }
      final keysInList = await readRecord(
        await writer.keys([await RecordWriter.stranger.id]),
        subject: 'server/keys',
      );
      expect(keysInList, isA<RecordNotRead>());
    });
  });

  group('the content', () {
    Map<String, Object?> number(Map<String, Object?> changes) => {
      'numbers': [
        {
          ...(RecordWriter.exampleOf(numbers)['numbers']! as List).first as Map,
          ...changes,
        },
      ],
    };

    // The same list as in `backend/test/public-records.spec.ts`.
    for (final (kind, wrongs) in [
      (
        alert,
        [
          {'alertId': 'rain'},
          {'alertId': 'alert_Rain'},
          {'category': 'weather'},
          {'source': 'person'},
          {'sender': ''},
          {'headline': 'a' * 121},
          {'headline': 'Two\nlines'},
          {'headline': 'Turned \u202e round'},
          {'area': ' Bole'},
          {'regionId': 'bole'},
          {'urgency': 'now'},
          {'severity': 'high'},
          {'certainty': 'sure'},
          {'steps': <Object?>[]},
          {
            'steps': [''],
          },
          {'steps': 'Go'},
          {'steps': List.filled(9, 'Go')},
          {'more': 1},
          {'sender': null},
        ],
      ),
      (
        numbers,
        [
          {'numbers': <Object?>[]},
          {'regionName': 1},
          number({'number': '*21*0911#'}),
          number({'number': '907#'}),
          number({'number': '9 0 7'}),
          number({'number': '1'}),
          number({'number': '++907'}),
          number({'number': 907}),
          number({'service': 'army'}),
          number({'source': ''}),
          number({'isConfirmedByService': 'yes'}),
          number({'checkedOn': '2026-02-30'}),
          number({'checkedOn': 'yesterday'}),
        ],
      ),
      (
        dropPoint,
        [
          {'dropPointId': 'bole'},
          {'directions': ''},
          {'latitudeE7': 900000001},
          {'longitudeE7': 38.79},
        ],
      ),
      (
        download,
        [
          {'kind': 'language'},
          {'kind': 'app'},
          {'version': 0},
          {'bytes': 0},
          {'sha256': 'A' * 64},
          {'path': 'https://example.org/a.pmtiles'},
          {'path': '//example.org/a.pmtiles'},
          {'path': '../secret.pem'},
          {'path': '/maps/a.pmtiles'},
          {'approvedBy': 'Somebody'},
          {'madeOn': null},
          {'endsOn': '2027-02-30'},
          {'endsOn': '2026-07-24'},
        ],
      ),
    ]) {
      test('of $kind is complete and nothing else', () {
        final good = RecordWriter.exampleOf(kind);
        expect(recordSubject(kind, good), isNotNull);
        for (final wrong in wrongs) {
          expect(
            recordSubject(kind, {...good, ...wrong}),
            isNull,
            reason: '$wrong',
          );
        }
        expect(recordSubject(kind, [good]), isNull);
        for (final field in good.keys) {
          expect(recordSubject(kind, {...good}..remove(field)), isNull);
        }
      });
    }

    test('of settings stays within limits that are built in', () {
      ServiceSettings read(Map<String, Object?> payload) => settingsIn((
        envelope: decodeExample(PayloadType.serviceSettings).envelope,
        payload: payload,
      ));
      const usual = ServiceSettings();

      final wild = read({
        'recordsEveryMinutes': 0,
        'changesEveryMinutes': 1 << 40,
        'sosWaitsSeconds': 60,
      });
      expect(wild.recordsEvery, const Duration(minutes: 5));
      expect(wild.changesEvery, const Duration(days: 1));
      final empty = read({'recordsEveryMinutes': 'often'});
      expect(empty.recordsEvery, usual.recordsEvery);
      expect(empty.changesEvery, usual.changesEvery);
    });

    test('of an alert becomes an alert that says it is practice', () {
      final read = alertIn(decodeExample(alert));
      expect(
        (read.kind, read.title, read.severity, read.steps.length),
        (IncidentType.flood, 'Heavy rain tonight', AlertSeverity.severe, 2),
      );
      expect(read.issuedAt, DateTime.utc(2026, 8, 5, 8, 15));
      expect(read.endsAt, DateTime.utc(2026, 8, 5, 20, 15));
      expect((read.isPractice, read.isProvenOfficial), (true, false));
      expect(read.isDangerToLife, isTrue);
    });

    test('of numbers becomes a list', () {
      final list = numbersIn(decodeExample(numbers));
      expect(
        (list.regionId, list.region),
        ('region_addis_ababa', 'Addis Ababa'),
      );
      expect(list.numbers.last.number, '+251111234567');
      expect(list.checkedOn, DateTime.utc(2026, 8));
    });
  });
}

SignedMessage decodeText(String text) => decodeCompact(
  Uri.parse(
    'data:;base64,${text.padRight((text.length + 3) ~/ 4 * 4, '=').replaceAll('-', '+').replaceAll('_', '/')}',
  ).data!.contentAsBytes(),
);

/// The message of the fixture for one kind.
SignedMessage decodeExample(String payloadType) {
  final record = (recordsFixture['records']! as List).cast<Map>().firstWhere(
    (it) => (it['envelope'] as Map)['payloadType'] == payloadType,
  );
  return (
    envelope: MessageEnvelope.fromJson(
      record['envelope']! as Map<String, Object?>,
    ),
    payload: record['payload']! as Object,
  );
}
