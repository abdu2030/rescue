import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/protocol/phone_capabilities.dart';
import 'package:rescue/core/protocol/receipt_state.dart';
import 'package:rescue/features/mesh_status/domain/message_exchange.dart';

import '../../support/open_sealed.dart';
import '../../support/proven_pair.dart';
import '../../support/stored_phone.dart';

/// Phones with the real storage, the real keys, and the real conversation. Only
/// the radio is missing.
void main() {
  final now = DateTime.utc(2026, 12, 30, 12);

  /// The phone [a] is near [others] until nobody has anything more to say. The
  /// others are too far from each other.
  Future<List<(PairedPhone, PairedPhone)>> meetAll(
    StoredPhone a,
    List<StoredPhone> others,
  ) async {
    PhoneCapabilities whatItTakes(Set<String> takes) =>
        PhoneCapabilities.ofThisVersion(takes: takes);
    final exchanges = [
      for (final phone in [a, ...others])
        MessageExchanges(openStock: () async => phone.stock, clock: () => now),
    ];
    final pairs = [
      for (final (i, b) in others.indexed)
        await pairPhones(
          first: whatItTakes(await a.stock.takes()),
          second: whatItTakes(await b.stock.takes()),
          devices: (await a.signer.identity(), await b.signer.identity()),
          name: '$i',
        ),
    ];
    for (final (i, (first, second)) in pairs.indexed) {
      exchanges[0].run(first.phone).ignore();
      exchanges[i + 1].run(second.phone).ignore();
    }
    var said = -1;
    int count() => pairs.fold(
      0,
      (sum, pair) => sum + pair.$1.said.length + pair.$2.said.length,
    );
    while (said != count()) {
      said = count();
      await Future<void>.delayed(const Duration(milliseconds: 400));
    }
    for (final exchange in exchanges) {
      exchange.dispose();
    }
    for (final (first, second) in pairs) {
      first.phone.talk.close();
      second.phone.talk.close();
    }
    return pairs;
  }

  Future<(PairedPhone, PairedPhone)> meet(StoredPhone a, StoredPhone b) async =>
      (await meetAll(a, [b])).single;

  test('an SOS travels over two phones, and its proofs come back', () async {
    final centre = await TestCentre.create();
    StoredPhone phone(int seed) {
      final phone = StoredPhone(seed, centreKey: centre.key, clock: () => now);
      addTearDown(phone.close);
      return phone;
    }

    final (author, carrier, last) = (phone(1), phone(2), phone(3));
    final id = await author.writeSos(description: 'on the roof');
    await author.outbox.correct(id, changes: {'peopleAffected': 3});
    Future<int> proofs() async {
      final own = await author.message(id);
      return author.store.receiptCount(own.messageId, ReceiptState.relayed);
    }

    await meet(author, carrier);
    expect(await author.stateOf(id), ReceiptState.relayed);
    expect(await proofs(), 1);

    await meet(carrier, last);
    expect(await last.store.inboundCount(), 2);
    expect(await proofs(), 1);

    await meet(carrier, author);
    expect(await proofs(), 2);

    // Nobody has anything new, so hardly a word is said.
    final (a, b) = await meet(carrier, author);
    expect([...a.gave, ...b.gave], isEmpty);
    expect(a.bytes + b.bytes, lessThan(1500));

    // The centre can read what the last phone has.
    final items = [
      for (final item in await last.stock.load())
        if (item.payloadType == PayloadType.sosCreated) item,
    ];
    final message = (await last.stock.give(items.single))!;
    expect((await centre.open(message))['description'], 'on the roof');
    expect(message.envelope.hopsMade, 3);
    for (final phone in [author, carrier, last]) {
      expect(await phone.refusals, isEmpty);
    }
  });

  test(
    'the same SOS from three phones is here once, with three ways',
    () async {
      final centre = await TestCentre.create();
      final phones = [
        for (var seed = 1; seed <= 5; seed++)
          StoredPhone(seed, centreKey: centre.key, clock: () => now),
      ];
      for (final phone in phones) {
        addTearDown(phone.close);
      }
      final [author, first, second, third, last] = phones;
      final id = await author.writeSos();
      await meetAll(author, [first, second]);
      await meet(second, third);
      final pairs = await meetAll(last, [first, second, third]);

      // Each of the three handed it over and has the same proof now.
      expect([
        for (final (_, other) in pairs) other.gave,
      ], everyElement(isNotEmpty));
      final own = await author.message(id);
      final ways = await last.store.waysOf(
        keyId: own.signatureKeyId,
        messageId: own.messageId,
      );
      expect([
        for (final way in ways) way.hopsMade,
      ], unorderedEquals([2, 2, 3]));
      final items = await last.stock.load();
      final sos = items.where((it) => it.payloadType == PayloadType.sosCreated);
      expect((await last.stock.give(sos.single))!.envelope.hopsMade, 3);
      for (final phone in phones) {
        expect(await phone.refusals, isEmpty);
      }

      // Whoever meets the author brings the proof of the last phone too.
      await meet(third, author);
      expect(
        await author.store.receiptCount(own.messageId, ReceiptState.relayed),
        4,
      );
    },
  );

  test('phones of a practice and of real use do not mix', () async {
    final centre = await TestCentre.create();
    final practice = StoredPhone(1, centreKey: centre.key, clock: () => now);
    final real = StoredPhone(
      2,
      centreKey: centre.key,
      clock: () => now,
      isExercise: false,
    );
    addTearDown(practice.close);
    addTearDown(real.close);
    final id = await practice.writeSos();
    await meet(practice, real);
    expect(await real.store.inboundCount(), 0);
    expect(await real.refusals, {'notAllowed': 1});
    expect(await practice.stateOf(id), ReceiptState.failed);
  });
}
