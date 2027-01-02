import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:rescue/core/persistence/local_database.dart';
import 'package:rescue/core/persistence/repositories.dart';
import 'package:rescue/core/protocol/compact_form.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/security/envelope_signing.dart';
import 'package:rescue/core/security/server_keys.dart';
import 'package:rescue/features/public_records/public_records.dart';

import 'memory_device_identities.dart';

/// What both sides agreed on, from `docs/protocol/fixtures/`.
final recordsFixture =
    jsonDecode(
          File(
            'docs/protocol/fixtures/public-records.v1.json',
          ).readAsStringSync(),
        )
        as Map<String, Object?>;

/// A server with a key made from a label, as in the fixtures.
class RecordWriter {
  RecordWriter(String label)
    : _signer = DeviceEnvelopeSigner(
        MemoryDeviceIdentities.withSeed(
          sha256.convert(utf8.encode(label)).bytes,
        ),
      );

  /// The one that is built into the app.
  static final builtIn = RecordWriter('rescuemesh test organisation');
  static final second = RecordWriter('rescuemesh test second server');
  static final stranger = RecordWriter('somebody else');

  final DeviceEnvelopeSigner _signer;
  int _counter = 0;

  Future<String> get id async => (await _signer.identity()).deviceId;

  Future<String> record(
    String payloadType,
    Map<String, Object?> payload, {
    DateTime? createdAt,
    DateTime? expiresAt,
    bool isExercise = true,
    Map<String, Object?> changes = const {},
  }) async {
    final at = createdAt ?? DateTime.utc(2026, 8, 5, 8);
    final counter = ++_counter;
    final envelope = await _signer.signJson({
      ...EnvelopeContent(
        envelopeId: 'env_$counter',
        messageId: 'msg_$counter',
        createdAt: at,
        expiresAt: expiresAt ?? at.add(const Duration(days: 3650)),
        nodeId: await id,
        logicalCounter: counter,
        priority: MessagePriority.low,
        trustLevel: SenderTrustLevel.organisation,
        isExercise: isExercise,
        audience: {'type': 'public', 'regionId': ?payload['regionId']},
        hopLimit: 0,
        payloadType: payloadType,
        payloadHash: payloadHashOf(payload),
        encryption: const {'mode': 'none'},
      ).toJson(),
      ...changes,
    });
    return textOf((envelope: envelope, payload: payload));
  }

  Future<String> alert(
    String id, {
    String headline = 'Heavy rain tonight',
    DateTime? createdAt,
    DateTime? expiresAt,
  }) => record(
    PayloadType.publicAlertIssued,
    {
      ...exampleOf(PayloadType.publicAlertIssued),
      'alertId': id,
      'headline': headline,
    },
    createdAt: createdAt,
    expiresAt: expiresAt ?? DateTime.utc(2026, 8, 5, 20),
  );

  Future<String> keys(List<String> ids, {DateTime? createdAt}) =>
      record(PayloadType.serverKeys, {'serverIds': ids}, createdAt: createdAt);

  Future<Map<String, Object?>> answer(
    List<Map<String, Object?>> changes, {
    Map<String, Object?> fields = const {},
    String? serverKeys,
  }) async {
    final answer = {
      'type': 'public.records.answer.v1',
      'after': null,
      'serverTime': '2026-08-05T09:00:00.000Z',
      'startsAgain': true,
      'changes': changes,
      'cursor': 'one',
      'hasMore': false,
      ...fields,
    };
    return {
      'answer': answer,
      'signature': (await _signer.signatureOf(answer)).toJson(),
      'serverKeys': ?serverKeys,
    };
  }

  static String textOf(SignedMessage message) =>
      base64Url.encode(encodeCompact(message)).replaceAll('=', '');

  /// The content of the fixture for one kind.
  static Map<String, Object?> exampleOf(String payloadType) {
    final records = (recordsFixture['records']! as List).cast<Map>();
    final found = records.firstWhere(
      (it) => (it['envelope'] as Map)['payloadType'] == payloadType,
    );
    return (found['payload'] as Map).cast<String, Object?>();
  }
}

/// The real storage, in memory.
class RecordsOnPhone {
  RecordsOnPhone(DateTime Function() clock, {required this.keys}) {
    stock = StoredRecords(
      DriftRescueMeshLocalStore(database),
      keys: keys,
      clock: clock,
    );
  }

  static Future<RecordsOnPhone> open(DateTime Function() clock) async =>
      RecordsOnPhone(clock, keys: ServerKeys(await RecordWriter.builtIn.id));

  final ServerKeys keys;
  final database = RescueMeshDatabase.memory();
  late final StoredRecords stock;

  Future<List<String>> subjects() async => [
    for (final row
        in await database
            .customSelect('SELECT subject FROM public_records ORDER BY subject')
            .get())
      row.read('subject'),
  ];
}

/// Shows [records] without any storage.
class KnownRecords implements RecordsStock {
  KnownRecords(this.records);

  PublicRecords records;

  @override
  Future<RecordsBookmark?> bookmark() async => RecordsBookmark(
    cursor: 'end',
    fetchedAt: records.fetchedAt ?? DateTime.now(),
    isComplete: true,
  );

  @override
  Future<void> keepPage(RecordsPage page, {required String? after}) async {}

  @override
  Future<PublicRecords> load() async => records;

  @override
  Future<ServiceSettings> settings() async => const ServiceSettings();
}

/// Answers each question with the next page, and the last one again and again.
class FakeRecordServer implements RecordServer {
  final asked = <String?>[];
  final pages = <RecordsPage>[];
  final problems = <NotFetchedException>[];
  int closed = 0;

  /// The server has not answered yet.
  Completer<void>? answering;

  @override
  Future<RecordsPage> pull({String? after}) async {
    asked.add(after);
    await answering?.future;
    if (problems.isNotEmpty) throw problems.removeAt(0);
    if (pages.isEmpty) return recordsPage('end');
    return pages.length > 1 ? pages.removeAt(0) : pages.single;
  }

  @override
  void close() => closed++;
}

RecordsPage recordsPage(
  String cursor, {
  List<RecordChange> changes = const [],
  bool hasMore = false,
  bool startsAgain = false,
  ({NamedServers named, String message})? serverKeys,
}) => RecordsPage(
  changes: changes,
  cursor: cursor,
  hasMore: hasMore,
  startsAgain: startsAgain,
  serverKeys: serverKeys,
);

Future<RecordPublished> publishedAlert(
  String id, {
  String headline = 'Heavy rain tonight',
  DateTime? createdAt,
  DateTime? expiresAt,
}) async => RecordPublished(
  'alert/$id',
  payloadType: PayloadType.publicAlertIssued,
  message: await RecordWriter.builtIn.alert(
    id,
    headline: headline,
    createdAt: createdAt,
    expiresAt: expiresAt,
  ),
);

Future<RecordPublished> published(
  String subject,
  String payloadType,
  Map<String, Object?> payload, {
  DateTime? expiresAt,
}) async => RecordPublished(
  subject,
  payloadType: payloadType,
  message: await RecordWriter.builtIn.record(
    payloadType,
    payload,
    expiresAt: expiresAt,
  ),
);

/// The shelter of the fixture, with [changes].
Future<RecordPublished> publishedPlace(
  Map<String, Object?> changes, {
  DateTime? expiresAt,
}) {
  final content = {...RecordWriter.exampleOf(PayloadType.place), ...changes}
    ..removeWhere((_, value) => value == null);
  return published(
    'place/${content['placeId']}',
    PayloadType.place,
    content,
    expiresAt: expiresAt,
  );
}
