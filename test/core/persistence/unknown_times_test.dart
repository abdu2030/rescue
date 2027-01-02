import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/persistence/evidence_store.dart';
import 'package:rescue/core/persistence/message_inbox.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/protocol/receipt_state.dart';

import '../../support/open_sealed.dart';
import '../../support/stored_phone.dart';

/// A phone whose battery was empty starts with a date that lies years back.
/// Without a network nobody corrects it.
void main() {
  const hour = Duration(hours: 1);
  final real = DateTime.utc(2027, 1, 2, 9);

  /// Each phone has a clock of its own.
  late DateTime now;
  late DateTime nowElsewhere;
  late TestCentre centre;
  late StoredPhone wrong;
  late StoredPhone right;

  setUp(() async {
    now = DateTime.utc(1970);
    nowElsewhere = real;
    centre = await TestCentre.create();
    wrong = StoredPhone(1, centreKey: centre.key, clock: () => now);
    right = StoredPhone(2, centreKey: centre.key, clock: () => nowElsewhere);
    addTearDown(wrong.close);
    addTearDown(right.close);
  });

  Future<int> offers(StoredPhone phone) async => [
    for (final item in await phone.stock.load())
      if (item.leavesAt != null &&
          item.payloadType != PayloadType.messageReceipt)
        item,
  ].length;

  /// Hands on everything that [from] offers, and the answers go back.
  Future<void> handOver(StoredPhone from, StoredPhone to) async {
    for (final item in await from.stock.load()) {
      if (item.leavesAt == null) continue;
      if (item.payloadType == PayloadType.messageReceipt) continue;
      final given = await from.outgoing.give(
        keyId: item.keyId,
        messageId: item.messageId,
      );
      final answer = await to.inbox.take(given!);
      // The answer about a photo comes with its last piece.
      if (answer == null) continue;
      await from.inbox.takeAnswer(
        answer,
        about: given.envelope,
        deviceId: await to.deviceId,
      );
    }
  }

  test(
    'other phones take an SOS, and it comes back that they have it',
    () async {
      for (final date in [DateTime.utc(1970), DateTime.utc(2019, 5, 1, 12)]) {
        now = date;
        final sos = await wrong.writeSos();
        await handOver(wrong, right);
        expect(await wrong.stateOf(sos), ReceiptState.relayed);
      }
      expect(await offers(right), 2);
      expect(await right.refusals, isEmpty);
      expect(await wrong.refusals, isEmpty);
    },
  );

  test('another phone keeps it for three days, and no longer', () async {
    await wrong.writeSos();
    await handOver(wrong, right);
    nowElsewhere = real.add(hour * 72 - const Duration(seconds: 1));
    await right.inbox.removeOld();
    expect(await offers(right), 1);
    nowElsewhere = real.add(hour * 72);
    await right.inbox.removeOld();
    expect(await right.store.inboundCount(), 0);
  });

  test('nobody can sign a longer life that way', () async {
    final sos = await wrong.writeSos();
    final given = (await wrong.give(sos))!;
    final forged = await wrong.signer.signJson({
      ...given.envelope.content,
      'expiresAt': '1970-01-04T00:00:00.001Z',
    });
    await expectLater(
      right.inbox.take((envelope: forged, payload: given.payload)),
      throwsA(
        isA<MessageRefusedException>().having(
          (error) => error.reason,
          'reason',
          MessageRefusal.notAllowed,
        ),
      ),
    );
  });

  test('a date that can be right still ends a message', () async {
    for (final date in [DateTime.utc(2026), real.subtract(hour * 72)]) {
      now = date;
      final sos = await wrong.writeSos();
      await expectLater(
        right.inbox.take((await wrong.give(sos))!),
        throwsA(isA<MessageRefusedException>()),
      );
    }
    expect(await right.refusals, {'tooOld': 2});
  });

  test('a report goes on for three days once the clock is right', () async {
    final sos = await wrong.writeSos();
    final report = await wrong.writeReport(photos: [Uint8List(100)]);
    await handOver(wrong, right);
    await wrong.inbox.removeOld();
    now = DateTime.utc(1970, 1, 9);
    await wrong.inbox.removeOld();
    await wrong.outgoingFiles.describeNew();
    expect(await wrong.filesOf(report), hasLength(1));
    // Its own time does not end it while nobody knows the real one.
    expect(await offers(wrong), 3);

    now = real;
    await wrong.inbox.removeOld();
    expect(await offers(wrong), 3);
    now = real.add(hour * 72 - const Duration(seconds: 1));
    await wrong.inbox.removeOld();
    expect(await offers(wrong), 3);
    expect(await wrong.give(sos), isNotNull);
    now = real.add(hour * 72);
    expect(await offers(wrong), 0);
  });

  test('a photo of it is described after the clock was corrected', () async {
    final report = await wrong.writeReport(photos: [Uint8List(100)]);
    await handOver(wrong, right);
    now = real;
    await wrong.outgoingFiles.describeNew();
    final file = messageOf((await wrong.filesOf(report)).single).envelope;
    expect(file.createdAt, real);
    expect(file.lifetime, hour * 72);
    await handOver(wrong, right);
    expect(await offers(right), 2);
  });

  test(
    'a photo from a phone with the right time ends with its report',
    () async {
      final report = await right.writeReport(photos: [Uint8List(100)]);
      await handOver(right, wrong);
      nowElsewhere = real.add(hour * 20);
      await right.outgoingFiles.describeNew();
      final file = messageOf((await right.filesOf(report)).single).envelope;
      expect(file.expiresAt, real.add(hour * 72));
    },
  );

  test('what it carries for others outlasts the correction', () async {
    await right.writeSos();
    await handOver(right, wrong);
    now = real.add(hour);
    await wrong.inbox.removeOld();
    expect(await offers(wrong), 1);
    now = real.add(hour * 72);
    await wrong.inbox.removeOld();
    expect(await offers(wrong), 0);
  });

  test('an unfinished report is not thrown away as an old one', () async {
    final evidence = DriftEvidenceStore(wrong.database);
    Future<void> begin(String id) =>
        evidence.upsertDraft(draftId: id, draftJson: '{}', now: now);
    await begin('wrong');
    now = real.subtract(hour * 24 * 40);
    await begin('old');
    now = real;
    await wrong.inbox.removeOld();
    await evidence.deleteEditingDraftsBefore(real.subtract(hour * 24 * 30));
    expect(
      [for (final draft in await evidence.editingDrafts()) draft.draftId],
      ['wrong'],
    );
  });
}
