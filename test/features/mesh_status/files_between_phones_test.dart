import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:rescue/core/device/supply_level.dart';
import 'package:rescue/core/persistence/repositories.dart';
import 'package:rescue/core/persistence/storage_counts.dart';
import 'package:rescue/core/protocol/attached_file.dart';
import 'package:rescue/core/protocol/compact_form.dart';
import 'package:rescue/core/protocol/incident_payload.dart';
import 'package:rescue/core/protocol/inventory_message.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/protocol/phone_capabilities.dart';
import 'package:rescue/core/protocol/receipt_state.dart';
import 'package:rescue/core/security/encrypted_file_codec.dart';
import 'package:rescue/features/mesh_status/domain/file_stock.dart';
import 'package:rescue/features/mesh_status/domain/message_exchange.dart';

import '../../support/open_sealed.dart';
import '../../support/proven_pair.dart';
import '../../support/stored_phone.dart';

Uint8List _photo(int bytes, [int seed = 1]) {
  final random = Random(seed);
  return Uint8List.fromList(List.generate(bytes, (_) => random.nextInt(256)));
}

const _piece = AttachedFile.pieceBytes;

/// Phones with the real storage, real files, and the real conversation. Only
/// the radio is missing.
void main() {
  late TestCentre centre;
  late DateTime now;

  setUp(() async {
    centre = await TestCentre.create();
    now = DateTime.utc(2026, 12, 30, 12);
  });

  StoredPhone phone(int seed, {int mostBytes = 200 * 1024 * 1024}) {
    final phone = StoredPhone(
      seed,
      centreKey: centre.key,
      clock: () => now,
      mostBytes: mostBytes,
    );
    addTearDown(phone.close);
    return phone;
  }

  /// Until [isOver], or until nobody says or does anything more.
  Future<(PairedPhone, PairedPhone)> meet(
    StoredPhone a,
    StoredPhone b, {
    Future<bool> Function()? isOver,
  }) async {
    final (first, second) = await pairPhones(
      first: PhoneCapabilities.ofThisVersion(takes: await a.stock.takes()),
      second: PhoneCapabilities.ofThisVersion(takes: await b.stock.takes()),
      devices: (await a.signer.identity(), await b.signer.identity()),
    );
    final exchanges = [
      for (final phone in [a, b])
        MessageExchanges(
          openStock: () async => phone.stock,
          clock: DateTime.now,
          readSupplies: () async =>
              (battery: SupplyLevel.enough, space: SupplyLevel.enough),
        ),
    ];
    exchanges[0].run(first.phone).ignore();
    exchanges[1].run(second.phone).ignore();
    var said = -1;
    int count() => first.said.length + second.said.length;
    final quiet = Stopwatch()..start();
    var turns = 0;
    // Turns count too, because a busy computer lets everything wait.
    final (limit, mostTurns) = isOver == null ? (400, 40) : (20000, 1000);
    while ((quiet.elapsedMilliseconds < limit || turns < mostTurns) &&
        !(await isOver?.call() ?? false)) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
      if (said == count()) {
        final before = quiet.elapsedMilliseconds;
        await a.filesAreDone();
        await b.filesAreDone();
        if (quiet.elapsedMilliseconds - before < 50) {
          turns++;
          continue;
        }
      }
      said = count();
      turns = 0;
      quiet.reset();
    }
    for (final exchange in exchanges) {
      exchange.dispose();
    }
    first.phone.talk.close();
    second.phone.talk.close();
    await a.filesAreDone();
    await b.filesAreDone();
    return (first, second);
  }

  Future<List<(int, String)>> carried(StoredPhone phone) async => [
    for (final row
        in await phone.database
            .customSelect('SELECT * FROM carried_files ORDER BY rowid')
            .get())
      (row.read('checked_pieces'), row.read('state')),
  ];

  List<File> filesIn(StoredPhone phone) => phone.carriedFolder.existsSync()
      ? phone.carriedFolder.listSync().whereType<File>().toList()
      : const [];

  /// How many phones signed that they have the whole file.
  Future<List<int>> proofs(StoredPhone author, String incidentId) async => [
    for (final file in await author.filesOf(incidentId))
      await author.store.receiptCount(file.messageId, ReceiptState.relayed),
  ];

  test(
    'a photo travels over two phones, and only the centre opens it',
    () async {
      final (author, carrier, last) = (phone(1), phone(2), phone(3));
      final photo = _photo(300 * 1024);
      final id = await author.writeReport(photos: [photo]);
      expect(await author.filesOf(id), isEmpty);

      await meet(author, carrier);
      expect(await carried(carrier), [(2, 'complete')]);
      expect(await proofs(author, id), [1]);
      final counts = await readStorageCounts(carrier.database, now);
      expect((counts.carriedReports, counts.carriedFiles), (1, 1));
      expect(counts.carriedBytes, filesIn(carrier).single.lengthSync());
      final own = await readStorageCounts(author.database, now);
      expect(own.messages, {ReceiptState.relayed: 1});
      await meet(carrier, last);
      expect(await carried(last), [(2, 'complete')]);
      // The carrier takes its receipt along to the writer.
      expect(await proofs(author, id), [1]);
      await meet(carrier, author);
      expect(await proofs(author, id), [2]);
      final file = (await author.filesOf(id)).single;
      expect(
        await carrier.store.carriedReceipts(
          messageId: file.messageId,
          authorId: await author.deviceId,
        ),
        isEmpty,
      );

      // The centre gets the description and the file from the last phone.
      final items = await last.stock.load();
      final message = (await last.stock.give(
        items.singleWhere(
          (item) => item.payloadType == PayloadType.attachmentAdded,
        ),
      ))!;
      final payload = message.payload as Map<String, Object?>;
      expect(AttachedFile.fromPayload(payload).count, 2);
      final secret = await centre.open((
        envelope: message.envelope,
        payload: payload['sealed']!,
      ));
      expect(secret['incidentId'], id);
      expect(secret['format'], encryptedFileFormat);
      final opened = await const EncryptedFileCodec().decryptToBytes(
        sourcePath: filesIn(last).single.path,
        key: base64Url.decode(base64Url.normalize(secret['key']! as String)),
        context: '${secret['attachmentId']}/${secret['variant']}',
        expectedContentHash:
            (await author.database
                    .customSelect('SELECT content_hash FROM evidence_variants')
                    .getSingle())
                .read('content_hash'),
      );
      expect(opened, photo);

      // What everybody can read says nothing about the photo.
      final readable = jsonEncode([message.envelope.toJson(), payload['file']]);
      for (final word in ['photo', 'camera', 'jpeg', 'original']) {
        expect(readable, isNot(contains(word)));
      }
      for (final phone in [author, carrier, last]) {
        expect(await phone.refusals, isEmpty);
      }
    },
  );

  test(
    '20 MB with five breaks and a closed app: no checked piece again',
    () async {
      final (author, carrier) = (phone(1), phone(2));
      final video = _photo(20 * 1024 * 1024);
      final id = await author.writeReport(photos: [video], areLocked: true);
      final starts = <int>[];
      for (var i = 0; i < 6; i++) {
        final before = (await carried(carrier)).firstOrNull?.$1 ?? 0;
        final (_, second) = await meet(
          author,
          carrier,
          isOver: i == 5
              ? () async => (await proofs(author, id)).firstOrNull == 1
              : () async =>
                    ((await carried(carrier)).firstOrNull?.$1 ?? 0) >=
                    before + 13,
        );
        // Both apps are closed, also in the middle of a piece.
        carrier.restart();
        author.restart();
        final asked = [
          for (final message in second.said)
            if (message case {
              'type': FetchMessage.type,
              'from': final int from,
            })
              from,
        ];
        expect(asked.where((from) => from < before * _piece), isEmpty);
        starts.add(asked.first ~/ _piece);
      }
      expect(
        starts,
        [0, 13, 26, 39, 52, 65].map((least) => greaterThanOrEqualTo(least)),
      );
      expect(await carried(carrier), [(80, 'complete')]);
      expect(filesIn(carrier).single.readAsBytesSync(), video);
      expect(await proofs(author, id), [1]);
      expect(await carrier.refusals, isEmpty);
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  /// The carrier has the description of one file, and nothing of the file.
  Future<(StoredPhone, StoredPhone, String, AttachedFile, String)> described(
    int bytes,
  ) async {
    final (author, carrier) = (phone(1), phone(2));
    final id = await author.writeReport(
      photos: [_photo(bytes)],
      areLocked: true,
    );
    await meet(
      author,
      carrier,
      isOver: () async => (await author.filesOf(id)).isNotEmpty,
    );
    final own = (await author.filesOf(id)).single;
    await carrier.database.customStatement('DELETE FROM carried_files');
    if (await carrier.store.inbound(
          keyId: own.signatureKeyId,
          messageId: own.messageId,
        ) ==
        null) {
      final message = await author.outgoing.give(
        keyId: own.signatureKeyId,
        messageId: own.messageId,
      );
      expect((await carrier.stock.take(message!)), (
        isHere: true,
        receipt: null,
      ));
    }
    carrier.restart();
    return (
      author,
      carrier,
      id,
      AttachedFile.fromPayload(jsonDecode(own.payloadJson)),
      own.messageId,
    );
  }

  group('a phone that carries a file', () {
    test('counts only what is on it when the app opens again', () async {
      final (author, carrier, _, _, _) = await described(3 * _piece);
      final item = (await carrier.stock.files.load()).single;
      expect((item.pieces, item.count), (0, 3));
      final data = _photo(3 * _piece);
      Future<void> add(int piece) => carrier.stock.files.add(
        item,
        piece: piece,
        data: data.sublist(piece * _piece, (piece + 1) * _piece),
      );
      await add(0);
      await add(1);
      expect(await carried(carrier), [(2, 'open')]);

      // The phone lost its power before everything was written.
      final file = filesIn(carrier).single;
      file.openSync(mode: FileMode.append)
        ..truncateSync(_piece + 100)
        ..closeSync();
      // Nobody knows this one any more.
      File(
        p.join(carrier.carriedFolder.path, 'left.rmev'),
      ).writeAsStringSync('x');
      carrier.restart();
      expect((await carrier.stock.files.load()).single.pieces, 1);
      expect(filesIn(carrier).map((file) => p.basename(file.path)), [
        p.basename(file.path),
      ]);
      await add(1);
      await add(2);
      expect(file.readAsBytesSync(), data);
      expect(await carried(carrier), [(3, 'complete')]);
      expect(await author.refusals, isEmpty);
    });

    test('refuses a damaged piece, and one for another place', () async {
      final (_, carrier, _, _, _) = await described(2 * _piece);
      final files = carrier.stock.files;
      final item = (await files.load()).single;
      final data = _photo(2 * _piece);
      final damaged = data.sublist(0, _piece)..[77] ^= 1;
      expect(
        await files.add(item, piece: 0, data: damaged),
        StoredPiece.damaged,
      );
      // Too short, and the piece after this one.
      expect(
        await files.add(item, piece: 0, data: data.sublist(0, _piece - 1)),
        StoredPiece.damaged,
      );
      expect(
        await files.add(item, piece: 0, data: data.sublist(_piece)),
        StoredPiece.damaged,
      );
      expect(await carried(carrier), [(0, 'open')]);
      expect(filesIn(carrier), isEmpty);
      expect(await carrier.refusals, {'notValid': 3});
      expect(await files.read(item, from: 0, length: 1), isNull);
    });

    test('finds a piece that the phone itself has damaged', () async {
      final (author, carrier, id, _, _) = await described(3 * _piece);
      final files = carrier.stock.files;
      final item = (await files.load()).single;
      final data = _photo(3 * _piece);
      for (final piece in [0, 1]) {
        await files.add(
          item,
          piece: piece,
          data: data.sublist(piece * _piece, (piece + 1) * _piece),
        );
      }
      final file = filesIn(carrier).single;
      final bytes = file.readAsBytesSync()..[_piece + 9] ^= 1;
      file.writeAsBytesSync(bytes);
      expect(
        await files.add(item, piece: 2, data: data.sublist(2 * _piece)),
        StoredPiece.damaged,
      );
      // The first piece is still right.
      expect(await carried(carrier), [(1, 'open')]);
      expect(await proofs(author, id), [0]);
      await meet(author, carrier);
      expect(await carried(carrier), [(3, 'complete')]);
      expect(file.readAsBytesSync(), data);
      expect(await proofs(author, id), [1]);
    });

    test('gives up a file whose description is wrong', () async {
      final (_, carrier, _, _, messageId) = await described(_piece);
      // Its writer signed the right piece and another hash of the whole file.
      await carrier.database.customStatement(
        '''
        UPDATE inbound_messages
        SET payload_json = json_set(payload_json, '\$.file.hash', ?)
        WHERE message_id = ?
      ''',
        ['A' * 43, messageId],
      );
      final files = carrier.stock.files;
      final item = (await files.load()).single;
      expect(
        await files.add(item, piece: 0, data: _photo(_piece)),
        StoredPiece.notKept,
      );
      expect(await carried(carrier), [(0, 'refused')]);
      expect(filesIn(carrier), isEmpty);
      expect(await files.load(), isEmpty);
      carrier.restart();
      expect(await carrier.stock.files.load(), isEmpty);
    });

    test('deletes the file with the report', () async {
      final (author, carrier, id, _, _) = await described(_piece + 1);
      await meet(author, carrier);
      expect(filesIn(carrier), hasLength(1));
      final item = (await carrier.stock.files.load()).single;

      await author.outbox.cancel(id, reason: CancellationReason.mistake);
      expect(await author.stock.files.load(), isEmpty);
      expect(await author.stock.files.read(item, from: 0, length: 1), isNull);
      await meet(author, carrier);
      expect(await carrier.stock.files.load(), isEmpty);
      expect(filesIn(carrier), isEmpty);
      expect(await carrier.stock.files.read(item, from: 0, length: 1), isNull);
    });

    test('deletes the file after three days', () async {
      final (author, carrier, _, _, _) = await described(10);
      await meet(author, carrier);
      expect(filesIn(carrier), hasLength(1));
      now = now.add(const Duration(days: 3));
      expect(await author.stock.files.load(), isEmpty);
      await carrier.inbox.removeOld();
      expect(await carrier.stock.files.load(), isEmpty);
      expect(filesIn(carrier), isEmpty);
    });
  });

  group('the place for files of others', () {
    test('goes to the more important report', () async {
      final carrier = phone(9, mostBytes: 2 * _piece);
      final (first, second, urgent) = (phone(1), phone(2), phone(3));
      final photos = [_photo(_piece + 100)];
      await first.writeReport(photos: photos, areLocked: true);
      await second.writeReport(photos: photos, areLocked: true);
      final id = await urgent.writeReport(
        priority: MessagePriority.urgent,
        photos: photos,
        areLocked: true,
      );
      await meet(first, carrier);
      expect(await carried(carrier), [(2, 'complete')]);
      // It is full, and what is here stays.
      final before = filesIn(carrier).single.path;
      await meet(second, carrier);
      expect(filesIn(carrier).single.path, before);

      await meet(urgent, carrier);
      expect(await carried(carrier), [(2, 'complete')]);
      expect(filesIn(carrier).single.path, isNot(before));
      expect(await proofs(urgent, id), [1]);
      // All three reports are here. A file never takes the place of a message.
      expect([
        for (final item in await carrier.stock.load())
          if (item.payloadType != PayloadType.messageReceipt) item.payloadType,
      ], hasLength(6));
    });

    test('does not go to one writer alone', () async {
      final (author, carrier) = (phone(1), phone(2));
      final id = await author.writeReport(photos: [_photo(5), _photo(6, 2)]);
      await meet(author, carrier);
      expect(await author.filesOf(id), hasLength(2));
      expect(filesIn(carrier), hasLength(2));
      // As if they were two videos.
      await carrier.database.customStatement(
        "UPDATE inbound_messages SET payload_json = "
        "json_set(payload_json, '\$.file.bytes', ?) WHERE payload_type = ?",
        [AttachedFile.mostBytes ~/ 2 + 1, PayloadType.attachmentAdded],
      );
      expect(await carrier.stock.files.load(), hasLength(1));
      expect(filesIn(carrier), hasLength(1));
    });

    test('shrinks when messages need it', () async {
      final carrier = phone(9, mostBytes: _piece + 20000);
      final author = phone(1);
      await author.writeReport(photos: [_photo(_piece)], areLocked: true);
      await meet(author, carrier);
      expect(await carried(carrier), [(1, 'complete')]);
      final other = phone(2);
      for (var i = 0; i < 3; i++) {
        await other.writeSos(description: 'x' * 5000);
      }
      await meet(other, carrier);
      expect(filesIn(carrier), isEmpty);
      expect(
        (await carrier.stock.load()).where(
          (item) => item.payloadType == PayloadType.sosCreated,
        ),
        hasLength(3),
      );
    });
  });

  test('nothing of a photo leaves before its report', () async {
    final (author, carrier) = (phone(1), phone(2));
    final id = await author.writeReport(photos: [_photo(50)]);
    await author.stock.files.load();
    await author.outgoingFiles.describeNew();
    expect(await author.filesOf(id), isEmpty);
    expect(await author.stock.files.load(), isEmpty);
    // It is still possible to delete the report without a trace.
    expect(await author.outbox.withdraw(id), isTrue);
    await meet(author, carrier);
    expect(await carrier.store.inboundCount(), 0);
  });

  test('nobody carries photos of a report that the centre refused', () async {
    final (author, _, id, _, _) = await described(10);
    expect(await author.stock.files.load(), hasLength(1));
    final report = await author.message(id);
    await author.store.recordReceipt(
      StoredReceipt(
        envelopeId: 'env_refusal',
        messageId: report.messageId,
        incidentId: id,
        state: ReceiptState.rejected,
        signerId: 'dev_centre',
        signedAt: now,
        receivedAt: now,
        envelopeJson: '{}',
        payloadJson: '{}',
      ),
    );
    expect(await author.stock.files.load(), isEmpty);
  });

  test('a phone without the key of a centre keeps its photos', () async {
    final author = StoredPhone(1, centreKey: null, clock: () => now);
    addTearDown(author.close);
    final id = await author.writeReport(photos: [_photo(50)]);
    await meet(author, phone(2));
    expect(await author.filesOf(id), isEmpty);
  });

  test('refuses a description that is not in the right form', () async {
    final (author, _, id, _, _) = await described(10);
    final own = (await author.filesOf(id)).single;
    final message = (await author.outgoing.give(
      keyId: own.signatureKeyId,
      messageId: own.messageId,
    ))!;
    final other = phone(5);
    final right = message.payload as Map<String, Object?>;
    final file = right['file']! as Map<String, Object?>;
    Future<bool> takes(Object payload) async {
      // Correctly signed, so only the form can be wrong.
      final envelope = await author.signer.signJson({
        ...message.envelope.content,
        'payloadHash': payloadHashJson(payloadHashOf(payload)),
      });
      final SignedMessage copy = (envelope: envelope, payload: payload);
      return (await other.stock.take(copy)).isHere;
    }

    for (final payload in <Object>[
      'text',
      {'file': file},
      {...right, 'more': 1},
      {
        ...right,
        'file': {...file, 'kind': 'photo'},
      },
      for (final change in <Map<String, Object?>>[
        {'bytes': 0},
        {'bytes': _piece + 1},
        {'bytes': AttachedFile.mostBytes + 1},
        {'pieceBytes': 1000},
        {'hash': 'abc'},
        {'pieces': ''},
        {'pieces': '${file['pieces']}AAAA'},
      ])
        {
          ...right,
          'file': {...file, ...change},
        },
    ]) {
      expect(await takes(payload), isFalse, reason: jsonEncode(payload));
    }
    expect(await takes(right), isTrue);
  });
}
