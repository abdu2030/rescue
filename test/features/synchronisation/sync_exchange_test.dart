import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/protocol/compact_form.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/security/envelope_signing.dart';
import 'package:rescue/core/security/server_keys.dart';
import 'package:rescue/features/synchronisation/synchronisation.dart';

import '../../support/memory_device_identities.dart';

/// Reads what the real server signed, see `docs/protocol/fixtures/`.
void main() {
  final example =
      jsonDecode(
            File(
              'docs/protocol/fixtures/synchronisation.v1.json',
            ).readAsStringSync(),
          )
          as Map<String, Object?>;
  final written = example['push']! as Map<String, Object?>;
  final organisationId = example['organisationId']! as String;
  final messages = <SignedMessage>[
    for (final message in example['messages']! as List)
      (
        envelope: MessageEnvelope.fromJson(
          (message as Map)['envelope'] as Map<String, Object?>,
        ),
        payload: message['payload'] as Object,
      ),
  ];
  final push = SyncPush(written['pushId']! as String, messages);
  final now = DateTime.utc(2026, 8, 5, 9);

  DeviceEnvelopeSigner signerFor(String label) => DeviceEnvelopeSigner(
    MemoryDeviceIdentities.withSeed(sha256.convert(utf8.encode(label)).bytes),
  );
  final server = signerFor(example['serverKeyLabel']! as String);
  final phone = signerFor(example['testKeyLabel']! as String);
  late String serverId;
  late String deviceId;
  setUpAll(() async {
    serverId = (await server.identity()).deviceId;
    deviceId = (await phone.identity()).deviceId;
  });

  /// The same answer with other content, signed by the server or somebody else.
  Future<Map<String, Object?>> changed(
    String name,
    Map<String, Object?> changes, {
    DeviceEnvelopeSigner? by,
  }) async {
    final answer = {
      ...(example[name]! as Map)['answer'] as Map<String, Object?>,
      ...changes,
    };
    return {
      'answer': answer,
      'signature': (await (by ?? server).signatureOf(answer)).toJson(),
    };
  }

  final [accepted, refused] = [
    for (final result
        in ((example['pushAnswer']! as Map)['answer'] as Map)['results']
            as List)
      result as Map<String, Object?>,
  ];

  const notAnswers = [
    null,
    'Welcome to our Wi-Fi',
    <Object?>[],
    <String, Object?>{},
    {'answer': <String, Object?>{}, 'signature': null},
    {'type': 'refusal.v1', 'reason': 'notAllowed'},
  ];

  group('sending', () {
    Future<List<CommandResult>> read(Object? json) =>
        push.readAnswer(json, keys: ServerKeys(serverId), deviceId: deviceId);

    test('writes a command exactly as the server expects it', () async {
      final sentAt = DateTime.parse(written['sentAt']! as String);
      final json = push.toJson(sentAt);
      Object? opened(Map<String, Object?> push) => [
        for (final command in push['commands']! as List)
          (
            (command as Map)['commandId'],
            jsonEncode(
              decodeCompact(
                base64Url.decode(
                  base64Url.normalize(command['message'] as String),
                ),
              ).envelope.toJson(),
            ),
          ),
      ];

      // The packed bytes may differ between two libraries, but not what is in
      // them.
      expect(opened(json), opened(written));
      expect({...json, 'commands': null}, {...written, 'commands': null});
      for (final (:envelope, :payload) in messages) {
        expect(envelope.payloadType, PayloadType.availabilityChanged);
        expect(envelope.hasRightAudience, isTrue);
        expect(envelope.matchesPayload(payload), isTrue);
        expect(
          (await phone.signJson(envelope.content)).signature.toJson(),
          envelope.signature.toJson(),
        );
      }
    });

    test('reads what became of each command', () async {
      final results = await read(example['pushAnswer']);

      expect(
        [for (final result in results) result.commandId],
        [for (final message in messages) message.envelope.messageId],
      );
      expect((results.first as CommandAccepted).at, now);
      expect(
        (results.last as CommandRefused).reason,
        CommandRefusal.notAllowed,
      );
    });

    test('keeps a command when it does not know the reason', () async {
      final results = await read(
        await changed('pushAnswer', {
          'results': [
            accepted,
            {...refused, 'reason': 'somethingNew'},
          ],
        }),
      );

      expect((results.last as CommandRefused).reason, CommandRefusal.notKnown);
    });

    test('believes nobody but the server', () async {
      for (final json in notAnswers) {
        await expectLater(read(json), throwsFormatException);
      }
      final real = example['pushAnswer']! as Map<String, Object?>;
      final answer = real['answer']! as Map<String, Object?>;
      await expectLater(
        read({
          ...real,
          'answer': {...answer, 'serverTime': '2026-08-05T10:00:00.000Z'},
        }),
        throwsFormatException,
      );
      await expectLater(
        read(await changed('pushAnswer', {}, by: phone)),
        throwsFormatException,
      );
    });

    test('believes only the answer to this push of this phone', () async {
      for (final changes in [
        {'type': 'sync.push.answer.v2'},
        {'pushId': 'push_00000000000000000000000000000000'},
        {'deviceId': 'dev_000000000000000000000000'},
        {
          'results': [accepted],
        },
        {
          'results': [refused, accepted],
        },
        {
          'results': [
            {...accepted, 'commandId': refused['commandId']},
            refused,
          ],
        },
        {
          'results': [
            accepted,
            {...refused, 'outcome': 'lost'},
          ],
        },
        {
          'results': [
            {...accepted, 'at': 'today'},
            refused,
          ],
        },
      ]) {
        await expectLater(
          read(await changed('pushAnswer', changes)),
          throwsFormatException,
          reason: '$changes',
        );
      }
    });
  });

  group('asking', () {
    Future<SyncPage> read(Object? json, {String? after}) => SyncPage.read(
      json,
      keys: ServerKeys(serverId),
      deviceId: deviceId,
      organisationId: organisationId,
      after: after,
    );

    test('asks from the start, or after the last cursor', () {
      expect(SyncPage.question('org_fire'), {
        'type': 'sync.pull.v1',
        'organisation': 'org_fire',
      });
      expect(SyncPage.question('org_fire', after: '5d0c.17'), {
        'type': 'sync.pull.v1',
        'organisation': 'org_fire',
        'after': '5d0c.17',
      });
    });

    test('reads what is new, and who wrote it', () async {
      final page = await read(example['pullAnswer']);

      expect(page.startsAgain, isTrue);
      expect(page.hasMore, isFalse);
      expect(page.cursor, endsWith('.1'));
      expect(page.serverTime, now);
      final change = page.changes.single as SubjectChanged;
      final {'accountId': accountId, 'regionId': regionId} = example;
      expect(change.subject, 'availability/$accountId/$regionId');
      expect(change.accountId, accountId);
      // Two hours before it was sent, on a clock that is 90 seconds behind.
      expect(change.writtenAt, DateTime.utc(2026, 8, 5, 7));
      final (:envelope, :payload) = decodeCompact(
        base64Url.decode(base64Url.normalize(change.message)),
      );
      expect(payload, {
        'accountId': example['accountId'],
        'availableMinutes': 480,
      });
      expect(envelope.messageId, messages.first.envelope.messageId);
      expect(await hasValidSignature(envelope), isTrue);
    });

    test('reads that something is gone, and what it cannot open', () async {
      final page = await read(
        await changed('pullAnswer', {
          'changes': [
            {'subject': 'availability/acc_dawit', 'removed': true},
            {
              'subject': 'something/new',
              'accountId': 'acc_dawit',
              'writtenAt': '2026-08-05T08:00:00.000Z',
              'message': 'a form of next year',
            },
          ],
        }),
      );

      expect(page.changes.first, isA<SubjectRemoved>());
      expect(
        (page.changes.last as SubjectChanged).message,
        'a form of next year',
      );
    });

    test('believes only the server, and only what it asked for', () async {
      for (final json in notAnswers) {
        await expectLater(read(json), throwsFormatException);
      }
      await expectLater(
        read(await changed('pullAnswer', {}, by: phone)),
        throwsFormatException,
      );
      for (final changes in [
        {'type': 'sync.push.answer.v1'},
        {'deviceId': 'dev_000000000000000000000000'},
        {'organisationId': 'org_water'},
        {'after': '5d0c.17'},
        {'cursor': null},
        {'hasMore': 'no'},
        {
          'changes': [
            {'subject': 'availability/acc_dawit'},
          ],
        },
      ]) {
        await expectLater(
          read(await changed('pullAnswer', changes)),
          throwsFormatException,
          reason: '$changes',
        );
      }
      await expectLater(
        read(example['pullAnswer'], after: '5d0c.17'),
        throwsFormatException,
      );
      final next = await changed('pullAnswer', {'after': '5d0c.17'});
      expect((await read(next, after: '5d0c.17')).changes, hasLength(1));
    });
  });

  test('never passes an organisation message on to another phone', () {
    final (:envelope, payload: _) = messages.first;

    expect(envelope.mayLeave, isFalse);
    expect(envelope.hopLimit, 0);
    expect(() => envelope.passedOn(now), throwsStateError);
  });
}
