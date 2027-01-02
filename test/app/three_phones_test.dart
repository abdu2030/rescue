import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/protocol/attached_file.dart';
import 'package:rescue/core/protocol/compact_form.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/protocol/receipt_state.dart';

import '../support/field_phone.dart';
import '../support/pretend_air.dart';

/// More walks than usual, for example to look for a rare mistake:
/// `flutter test --dart-define=WALKS=40 --dart-define=FIRST_WALK=100`.
const _walks = int.fromEnvironment('WALKS', defaultValue: 2);
const _firstWalk = int.fromEnvironment('FIRST_WALK', defaultValue: 1);

/// Phones that walk around. Only the clock, the radio, and the internet are not
/// real.
class _Field {
  _Field(this.tester, {int seed = 1, int bytesPerSecond = 20000}) {
    air = PretendAir(
      now: () => now,
      seed: seed,
      bytesPerSecond: bytesPerSecond,
    );
  }

  final WidgetTester tester;
  late final _start = tester.binding.clock.now();
  late final PretendAir air;
  late final FieldCentre centre;
  final phones = <FieldPhone>[];

  /// Files are real, so they need the real time too.
  bool hasFiles = false;

  DateTime get now => DateTime.utc(
    2026,
    12,
    31,
    9,
  ).add(tester.binding.clock.now().difference(_start));

  Future<void> begin() async => centre = await FieldCentre.create(() => now);

  /// Its clock may be wrong by [clockError].
  FieldPhone phone({
    bool hasInternet = false,
    Duration clockError = Duration.zero,
    List<SignedMessage>? lies,
  }) {
    final phone = FieldPhone(
      phones.length + 1,
      air: air,
      centre: centre,
      hasInternet: hasInternet,
      lies: lies,
      clock: () => now.add(clockError),
    )..open();
    phones.add(phone);
    return phone;
  }

  Future<void> pass(Duration time) async {
    if (!hasFiles) return tester.pump(time);
    const step = Duration(milliseconds: 50);
    for (var passed = Duration.zero; passed < time; passed += step) {
      await tester.pump(step);
      await _work();
    }
  }

  Future<void> _work() => tester.runAsync(() => Future<void>.delayed(.zero));

  /// The clock stands still until [work] with real files is done.
  Future<T> wait<T>(Future<T> work) async {
    var isDone = false;
    work.whenComplete(() => isDone = true).ignore();
    while (!isDone) {
      await _work();
      await tester.pump();
    }
    return work;
  }

  /// How long it took. Fails after [limit].
  Future<Duration> until(
    Future<bool> Function() isTrue, {
    Duration limit = const Duration(minutes: 5),
  }) async {
    final from = now;
    while (!await isTrue()) {
      if (now.difference(from) > limit) fail('Not true after $limit.');
      await pass(const Duration(milliseconds: 100));
    }
    return now.difference(from);
  }

  Future<void> end() async {
    for (final phone in phones) {
      phone.close();
    }
    await pass(const Duration(minutes: 1));
    await wait(Future.wait([for (final phone in phones) phone.stored.close()]));
    await pass(const Duration(seconds: 1));
  }
}

Uint8List _video(int seed, {int megabytes = 20}) {
  final random = Random(seed);
  return Uint8List.fromList(
    List.generate(megabytes * 1024 * 1024, (_) => random.nextInt(256)),
  );
}

void main() {
  testWidgets('an SOS goes over a carrier to the centre, and back', (
    tester,
  ) async {
    final field = _Field(tester);
    await field.begin();
    final author = field.phone();
    final carrier = field.phone();
    final gateway = field.phone(hasInternet: true);
    final id = await author.stored.writeSos();
    final messageId = (await author.stored.message(id)).messageId;
    Future<bool> isNow(ReceiptState state) async =>
        await author.stored.stateOf(id) == state;

    author.bring(carrier);
    await field.until(() => isNow(ReceiptState.relayed));
    author.part(carrier);
    carrier.bring(gateway);
    await field.until(() async => field.centre.reports.isNotEmpty);
    expect(field.centre.reports[messageId]!['description'], 'on the roof');
    expect(field.centre.hops[messageId], 2);
    // Nobody has told the author yet.
    await field.pass(const Duration(minutes: 1));
    expect(await isNow(ReceiptState.relayed), isTrue);
    carrier.part(gateway);
    carrier.bring(author);
    await field.until(() => isNow(ReceiptState.received));
    expect(field.centre.repeats, 0);
    await field.end();
  });

  testWidgets('an SOS passes the videos on all sides of a phone', (
    tester,
  ) async {
    // What two phones measured over Bluetooth.
    final field = _Field(tester, bytesPerSecond: 2000)..hasFiles = true;
    await field.begin();
    final middle = field.phone();
    final others = [for (var i = 0; i < 3; i++) field.phone()];
    for (final (i, other) in others.take(2).indexed) {
      await field.wait(
        other.stored.writeReport(
          // More than the radio can take during this test.
          photos: [_video(i, megabytes: 2)],
          areLocked: true,
        ),
      );
    }
    others.forEach(middle.bring);
    await field.until(() async => middle.nearby!.phones.length == 3);
    // The fingerprints of the videos need real time.
    await field.until(() async => field.air.bytes > 60000);

    // Until the first video is complete, and also goes out to the others.
    for (var i = 0; i < 24; i++) {
      final writer = field.phones[i % 4];
      final before = field.air.bytes;
      await field.pass(Duration(milliseconds: 20000 + i * 170 % 2500));
      // The videos are on their way. On a busy computer the files are slower.
      await field.until(() async => field.air.bytes - before > 20 * 1000);

      final id = await writer.stored.writeSos();
      final sos = await writer.stored.message(id);
      final next = writer == middle ? others : [middle];
      final time = await field.until(() async {
        for (final phone in next) {
          if (await phone.has(sos)) return true;
        }
        return false;
      });
      // The radio needs half a second for one part of a video. Up to two of them
      // are in front of the name of the SOS, and again of the question for it.
      expect(time, lessThan(const Duration(seconds: 4)));
      for (final phone in field.phones) {
        if (phone == writer) continue;
        await field.until(
          () => phone.has(sos),
          limit: const Duration(seconds: 6),
        );
      }
    }
    await field.end();
  });

  testWidgets('20 MB over a carrier, with five breaks on each way', (
    tester,
  ) async {
    final field = _Field(tester, bytesPerSecond: 400000)..hasFiles = true;
    await field.begin();
    final author = field.phone();
    final carrier = field.phone();
    final last = field.phone();
    final video = _video(1);
    final id = await field.wait(
      author.stored.writeReport(photos: [video], areLocked: true),
    );
    Future<int> piecesOn(FieldPhone phone) async =>
        (await phone.stored.database
                .customSelect(
                  'SELECT COALESCE(SUM(checked_pieces), 0) AS n '
                  'FROM carried_files',
                )
                .getSingle())
            .read('n');

    for (final (from, to) in [(author, carrier), (carrier, last)]) {
      final before = field.air.bytes;
      for (var i = 1; i <= 6; i++) {
        from.bring(to);
        await field.until(
          () async => await piecesOn(to) >= min(i * 14, 80),
          limit: const Duration(minutes: 10),
        );
        if (i == 6) {
          // It compares the whole file, and then the receipt is on its way.
          await field.wait(to.stored.filesAreDone());
          await field.pass(const Duration(seconds: 5));
        }
        from.part(to);
        if (i.isEven) (i == 2 ? from : to).close();
        await field.pass(const Duration(seconds: 40));
        if (i.isEven) (i == 2 ? from : to).open();
      }
      expect(
        field.air.bytes - before,
        lessThan(video.length + 2 * AttachedFile.pieceBytes),
      );
    }
    final file = last.stored.carriedFolder.listSync().single as File;
    expect(await field.wait(file.readAsBytes()), video);

    // The proofs of both phones go back to the author.
    carrier.bring(author);
    final description = (await author.stored.filesOf(id)).single;
    await field.until(
      () async =>
          await author.stored.store.receiptCount(
            description.messageId,
            ReceiptState.relayed,
          ) ==
          2,
    );
    for (final phone in field.phones) {
      expect(await phone.stored.refusals, isEmpty);
    }
    await field.end();
  });

  testWidgets('a line of phones: the eighth is the last one', (tester) async {
    final field = _Field(tester);
    await field.begin();
    for (var i = 0; i < 9; i++) {
      field.phone();
    }
    final [author, ...others] = field.phones;
    for (var i = 1; i < field.phones.length; i++) {
      field.phones[i].bring(field.phones[i - 1]);
    }
    final id = await author.stored.writeSos();
    final sos = await author.stored.message(id);
    await field.pass(const Duration(minutes: 10));
    expect(
      [for (final phone in others) await phone.has(sos)],
      [for (var i = 0; i < 8; i++) i < 7],
    );

    // The ninth has nothing to upload. The eighth may not pass it on, but it can
    // still hand it to the centre.
    others[7].hasInternet = true;
    await field.pass(const Duration(minutes: 2));
    expect(field.centre.reports, isEmpty);
    others[6].hasInternet = true;
    await field.until(() async => field.centre.reports.isNotEmpty);
    expect(field.centre.hops.values, [7]);
    await field.until(
      () async => await author.stored.stateOf(id) == ReceiptState.received,
      limit: const Duration(minutes: 10),
    );
    await field.end();
  });

  testWidgets('a crowd writes twelve SOS, and one phone has internet', (
    tester,
  ) async {
    final field = _Field(tester);
    await field.begin();
    for (var i = 0; i < 12; i++) {
      field.phone(hasInternet: i == 11);
    }
    for (final (i, phone) in field.phones.indexed) {
      field.phones.skip(i + 1).forEach(phone.bring);
    }
    await field.pass(const Duration(minutes: 2));
    final written = [
      for (final phone in field.phones) (phone, await phone.writeSos()),
    ];
    await field.pass(const Duration(minutes: 1));
    expect(field.centre.reports, hasLength(12));
    for (final (phone, id) in written) {
      expect(await phone.stored.stateOf(id), ReceiptState.received);
    }
    await field.end();
  });

  testWidgets('an SOS that ended in the pocket of a carrier goes no further', (
    tester,
  ) async {
    final field = _Field(tester);
    await field.begin();
    final author = field.phone();
    final carrier = field.phone();
    final gateway = field.phone(hasInternet: true);
    final id = await author.stored.writeSos();
    author.bring(carrier);
    await field.until(
      () async => await author.stored.stateOf(id) == ReceiptState.relayed,
    );
    author.part(carrier);
    await field.pass(const Duration(hours: 71));
    expect(await carrier.stored.store.inboundCount(), 1);
    await field.pass(const Duration(hours: 2));

    carrier.hasInternet = true;
    carrier.bring(gateway);
    await field.until(() async => carrier.nearby!.phones.isNotEmpty);
    await field.pass(const Duration(minutes: 5));
    expect(field.centre.reports, isEmpty);
    // It says who was near whom, so it does not stay either.
    for (final phone in [carrier, gateway]) {
      expect(await phone.stored.store.inboundCount(), 0);
      expect(await phone.stored.refusals, isEmpty);
    }
    await field.end();
  });

  testWidgets('a false phone plays old and changed messages', (tester) async {
    final field = _Field(tester);
    await field.begin();
    final author = field.phone();
    final gateway = field.phone(hasInternet: true);
    Future<SignedMessage> write() async =>
        (await author.stored.give(await author.stored.writeSos()))!;
    SignedMessage change(SignedMessage message, Map<String, Object?> change) =>
        (
          envelope: MessageEnvelope.fromJson({
            ...message.envelope.toJson(),
            ...change,
          }),
          payload: message.payload,
        );
    final old = await write();
    await field.pass(const Duration(hours: 73));
    final good = await write();
    final liar = field.phone(
      lies: [
        old,
        change(await write(), {'hopLimit': 32}),
        change(await write(), {
          'expiresAt': protocolTimestamp(
            field.now.add(const Duration(hours: 71)),
          ),
        }),
        (envelope: (await write()).envelope, payload: good.payload),
        good,
      ],
    );
    liar.bring(gateway);
    await field.until(() async => field.centre.reports.isNotEmpty);
    await field.pass(const Duration(minutes: 5));
    expect(field.centre.reports.keys, [good.envelope.messageId]);
    expect(await gateway.stored.refusals, {'tooOld': 1, 'notValid': 3});
    // One phone with false messages does not lose its place, because it may only
    // carry them for somebody else.
    expect(gateway.nearby!.phones, hasLength(1));
    await field.end();
  });

  for (var seed = _firstWalk; seed < _firstWalk + _walks; seed++) {
    testWidgets('walk $seed: six phones, and everything goes wrong', (
      tester,
    ) async {
      final field = _Field(tester, seed: seed);
      await field.begin();
      field.air.breaksAfter = seed.isEven ? 12000 : 40000;
      field.centre.losesAnswers = 0.3;
      for (var i = 0; i < 6; i++) {
        field.phone(
          hasInternet: i == 5,
          clockError: Duration(minutes: (i - 2) * 20),
        );
      }
      final random = field.air.random;
      final reports = <(FieldPhone, String)>[];
      final cancelled = <String>{};
      for (var minute = 0; minute < 60; minute++) {
        for (final (i, phone) in field.phones.indexed) {
          // On average, 2 minutes together and 8 minutes apart.
          for (final other in field.phones.skip(i + 1)) {
            if (phone.isNear(other)) {
              if (random.nextInt(2) == 0) phone.part(other);
            } else if (random.nextInt(8) == 0) {
              phone.bring(other);
            }
          }
          if (random.nextInt(15) == 0) {
            phone.close();
            await field.pass(const Duration(seconds: 2));
            phone.open();
          }
          if (random.nextInt(30) == 0) {
            phone.radio.switchBluetooth(isOn: false);
            await field.pass(const Duration(seconds: 2));
            phone.radio.switchBluetooth(isOn: true);
          }
        }
        // Phones carry three open SOS of one writer.
        if (minute < 40 && minute % 4 == 0) {
          final phone = field.phones[reports.length % 5];
          reports.add((phone, await phone.writeSos()));
        }
        if (minute < 40 && minute % 5 == 2) {
          final (phone, id) = reports[random.nextInt(reports.length)];
          if (cancelled.contains(id)) continue;
          if (random.nextInt(4) == 0) {
            cancelled.add(id);
            await phone.cancelSos(id);
          } else {
            await phone.stored.outbox.correct(
              id,
              changes: {'peopleAffected': minute},
            );
          }
        }
        await field.pass(const Duration(minutes: 1));
      }

      // Later everybody meets the phone with internet once.
      final gateway = field.phones.last;
      for (final phone in field.phones.take(5)) {
        for (final other in field.phones) {
          if (other != phone && phone.isNear(other)) phone.part(other);
        }
        phone.bring(gateway);
        await field.pass(const Duration(minutes: 5));
      }
      for (final (phone, id) in reports) {
        for (final message in await phone.stored.store.messagesForIncident(
          id,
        )) {
          final isOver =
              cancelled.contains(id) &&
              message.payloadType != PayloadType.incidentCancelled;
          final states = [
            ReceiptState.received.name,
            if (isOver) ReceiptState.cancelled.name,
          ];
          expect(states, contains(message.receiptState));
          if (message.receiptState == ReceiptState.received.name) {
            expect(field.centre.reports, contains(message.messageId));
          }
        }
      }
      for (final phone in field.phones) {
        expect(await phone.stored.refusals, isEmpty);
      }
      await field.end();
    });
  }
}
