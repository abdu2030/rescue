import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/device/supply_level.dart';
import 'package:rescue/core/protocol/attached_file.dart';
import 'package:rescue/core/protocol/inventory_message.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/protocol/phone_capabilities.dart';
import 'package:rescue/features/mesh_status/domain/file_exchange.dart';
import 'package:rescue/features/mesh_status/domain/known_phones.dart';
import 'package:rescue/features/mesh_status/domain/message_exchange.dart';
import 'package:rescue/features/mesh_status/domain/phone_talk.dart';

import '../../support/fake_message_stock.dart';
import '../../support/proven_pair.dart';

Uint8List _file(int bytes) {
  final random = Random(bytes);
  return Uint8List.fromList(List.generate(bytes, (_) => random.nextInt(256)));
}

const _piece = AttachedFile.pieceBytes;

/// The first phone has files, and the second one wants them. Only the clock and
/// the radio are not real.
class _Meeting {
  _Meeting(this.tester);

  final WidgetTester tester;
  late final _start = tester.binding.clock.now();

  /// Goes on with the time of the test.
  DateTime get now => DateTime.utc(
    2026,
    12,
    30,
  ).add(tester.binding.clock.now().difference(_start));

  final here = FakeMessageStock();
  final there = FakeMessageStock();
  Supplies suppliesHere = _enough;
  Supplies suppliesThere = _enough;
  late final exchanges = [
    MessageExchanges(
      openStock: () async => here,
      clock: () => now,
      readSupplies: () async => suppliesHere,
    ),
    MessageExchanges(
      openStock: () async => there,
      clock: () => now,
      readSupplies: () async => suppliesThere,
    ),
  ];
  late PairedPhone a;
  late PairedPhone b;
  final refusals = <Refusal>[];

  static const Supplies _enough = (
    battery: SupplyLevel.enough,
    space: SupplyLevel.enough,
  );

  Future<void> meet({
    int? bytesPerSecond,
    PhoneCapabilities second = takesAll,
  }) async {
    final pair = await pairPhones(
      bytesPerSecond: bytesPerSecond,
      second: second,
    );
    a = pair.$1;
    b = pair.$2;
    for (final (i, end) in [a, b].indexed) {
      exchanges[i].run(end.phone).catchError((Object error) {
        refusals.add((error as RefusedException).reason);
      }).ignore();
    }
  }

  void part() {
    a.phone.talk.close();
    b.phone.talk.close();
  }

  Future<void> end() async {
    part();
    for (final exchange in exchanges) {
      exchange.dispose();
    }
    // What the radio still had to send.
    await pass(const Duration(seconds: 1));
  }

  Future<void> pass(Duration time, {int milliseconds = 50}) async {
    final step = Duration(milliseconds: milliseconds);
    for (var passed = Duration.zero; passed < time; passed += step) {
      await tester.pump(step);
    }
  }

  /// The parts that the second phone asked for, as the first byte of each.
  List<int> get asked => [
    for (final message in b.said)
      if (message case {'type': FetchMessage.type, 'from': final int from})
        from,
  ];
}

void main() {
  testWidgets('a photo travels, and a third phone can get it next', (
    tester,
  ) async {
    final meeting = _Meeting(tester);
    final photo = _file(2 * _piece + 1000);
    meeting.here.files.place('photo', photo, isHere: true);
    meeting.there.files.place('photo', photo);
    await meeting.meet();
    await meeting.pass(const Duration(seconds: 2), milliseconds: 1);

    expect(meeting.there.files.has('photo'), isTrue);
    expect(meeting.there.files.taken, [
      ('photo', 0),
      ('photo', 1),
      ('photo', 2),
    ]);
    // Now the second phone says that it has all pieces too.
    final told = meeting.b.said.lastWhere(
      (message) => message['type'] == FilesMessage.type,
    );
    expect((told['pieces']! as Map).values, [3]);
    expect(meeting.refusals, isEmpty);
    await meeting.end();
  });

  testWidgets('no checked piece is sent twice after five broken connections', (
    tester,
  ) async {
    final meeting = _Meeting(tester);
    final video = _file(20 * _piece);
    meeting.here.files.place('video', video, isHere: true);
    meeting.there.files.place('video', video);
    final starts = <int>[];
    for (var i = 0; i < 6; i++) {
      final before = meeting.there.files.taken.length;
      await meeting.meet(bytesPerSecond: 2000000);
      while (meeting.there.files.taken.length < before + 3 && i < 5) {
        await tester.pump(const Duration(milliseconds: 1));
      }
      if (i == 5) {
        await meeting.pass(const Duration(seconds: 2), milliseconds: 1);
      }
      meeting.part();
      await tester.pump(const Duration(milliseconds: 20));
      final checked = before * _piece;
      expect(meeting.asked.where((from) => from < checked), isEmpty);
      starts.add(meeting.asked.first);
    }
    expect(meeting.there.files.has('video'), isTrue);
    expect(starts, [0, 3, 6, 9, 12, 15].map((piece) => piece * _piece));
    expect(meeting.there.files.taken, [
      for (var i = 0; i < 20; i++) ('video', i),
    ]);
    // Only what was on its way at the moment of each break got lost.
    expect(meeting.here.files.given, lessThan(video.length + 5 * _piece));
    await meeting.end();
  });

  testWidgets('a photo arrives although the phones never meet for long', (
    tester,
  ) async {
    final meeting = _Meeting(tester);
    final photo = _file(2 * _piece);
    meeting.here.files.place('photo', photo, isHere: true);
    meeting.there.files.place('photo', photo);
    var meetings = 0;
    while (!meeting.there.files.has('photo')) {
      expect(++meetings, lessThan(8));
      // Not enough for one piece over Bluetooth.
      await meeting.meet(bytesPerSecond: 2000);
      await meeting.pass(const Duration(minutes: 1));
      meeting.part();
      await meeting.pass(const Duration(seconds: 20));
    }
    // Only the part that was on its way got lost each time.
    expect(meeting.here.files.given, lessThan(photo.length + 7 * 2048));
    await meeting.end();
  });

  testWidgets('forgets a piece that came from somewhere else meanwhile', (
    tester,
  ) async {
    final meeting = _Meeting(tester);
    final photo = _file(_piece + 5000);
    meeting.here.files.place('photo', photo, isHere: true);
    meeting.there.files.place('photo', photo);
    await meeting.meet(bytesPerSecond: 2000);
    await meeting.pass(const Duration(minutes: 1));
    meeting.part();
    await meeting.pass(const Duration(seconds: 20));

    meeting.there.files.here['photo'] = photo.sublist(0, _piece);
    await meeting.meet(bytesPerSecond: 2000);
    await meeting.pass(const Duration(seconds: 20));
    expect(meeting.asked.first, _piece);
    expect(meeting.there.files.taken, [('photo', 1)]);
    expect(meeting.there.files.has('photo'), isTrue);
    await meeting.end();
  });

  testWidgets('keeps the beginning of three pieces in memory, not more', (
    tester,
  ) async {
    final meeting = _Meeting(tester);
    final photos = [for (var i = 0; i < 4; i++) _file(_piece + i)];
    Future<int> begin(int photo) async {
      for (final end in [meeting.here, meeting.there]) {
        end.files.right.clear();
      }
      meeting.here.files.place('photo $photo', photos[photo], isHere: true);
      meeting.there.files.place('photo $photo', photos[photo]);
      await meeting.meet(bytesPerSecond: 2000);
      await meeting.pass(const Duration(seconds: 10));
      meeting.part();
      await meeting.pass(const Duration(seconds: 20));
      return meeting.asked.first;
    }

    for (var i = 0; i < 4; i++) {
      expect(await begin(i), 0);
    }
    expect(await begin(1), greaterThan(0));
    expect(await begin(0), 0);
    await meeting.end();
  });

  testWidgets('a piece that one phone began wrongly can be asked for again', (
    tester,
  ) async {
    final meeting = _Meeting(tester);
    final photo = _file(_piece + 5);
    meeting.here.files
      ..place('photo', photo, isHere: true)
      ..isDamaged = true;
    meeting.there.files.place('photo', photo);
    await meeting.meet(bytesPerSecond: 2000);
    await meeting.pass(const Duration(minutes: 1));
    expect(meeting.there.files.taken, isEmpty);
    meeting.part();
    await meeting.pass(const Duration(seconds: 20));

    meeting.here.files.isDamaged = false;
    await meeting.meet(bytesPerSecond: 20000);
    await meeting.pass(const Duration(minutes: 1));
    expect(meeting.there.files.taken, [
      ('photo', 0),
      ('photo', 0),
      ('photo', 1),
    ]);
    expect(meeting.there.files.has('photo'), isTrue);
    await meeting.end();
  });

  for (final (name, isGiver) in [
    ('of the phone that gives the video', true),
    ('of the phone that gets the video', false),
  ]) {
    testWidgets('a new SOS $name passes the video within 2 seconds', (
      tester,
    ) async {
      final meeting = _Meeting(tester);
      final video = _file(80 * _piece);
      meeting.here.files.place('video', video, isHere: true);
      meeting.there.files.place('video', video);
      // What two phones measured over Bluetooth.
      await meeting.meet(bytesPerSecond: 2000);
      await meeting.pass(const Duration(seconds: 60));
      expect(meeting.here.files.given, greaterThan(50000));

      // At another moment of a part each time.
      for (var i = 0; i < 8; i++) {
        await meeting.pass(Duration(milliseconds: 1000 + i * 130));
        final (stock, end) = isGiver
            ? (meeting.here, meeting.a)
            : (meeting.there, meeting.b);
        stock.add([stockItem('sos $i', priority: MessagePriority.critical)]);
        final start = meeting.now;
        while (!stock.given.contains('sos $i')) {
          await tester.pump(const Duration(milliseconds: 10));
        }
        expect(
          meeting.now.difference(start),
          lessThan(const Duration(seconds: 2)),
        );
        await meeting.pass(const Duration(seconds: 3));
        expect(end.gave, contains('sos $i'));
      }
      final given = meeting.here.files.given;
      await meeting.pass(const Duration(seconds: 10));
      expect(meeting.here.files.given, greaterThan(given));
      expect(meeting.refusals, isEmpty);
      await meeting.end();
    });
  }

  testWidgets('messages go first, also when a file could begin', (
    tester,
  ) async {
    final meeting = _Meeting(tester);
    final photo = _file(3000);
    meeting.here.files.place('photo', photo, isHere: true);
    meeting.there.files.place('photo', photo);
    meeting.here.add([for (var i = 0; i < 5; i++) stockItem('report $i')]);
    await meeting.meet(bytesPerSecond: 2000);
    while (meeting.there.taken.length < 5) {
      expect(meeting.here.files.given, 0);
      await tester.pump(const Duration(milliseconds: 20));
    }
    await meeting.pass(const Duration(seconds: 10));
    expect(meeting.there.files.has('photo'), isTrue);
    await meeting.end();
  });

  testWidgets('a damaged piece is refused and asked for again', (tester) async {
    final meeting = _Meeting(tester);
    final photo = _file(_piece + 5);
    meeting.here.files
      ..place('photo', photo, isHere: true)
      ..isDamaged = true;
    meeting.there.files.place('photo', photo);
    await meeting.meet();
    await meeting.pass(const Duration(seconds: 2), milliseconds: 1);
    // Three times, and then not from this phone for a while.
    expect(meeting.there.files.taken, List.filled(3, ('photo', 0)));
    expect(meeting.there.files.here['photo'], isEmpty);

    meeting.here.files.isDamaged = false;
    await meeting.pass(const Duration(minutes: 14), milliseconds: 1000);
    expect(meeting.there.files.taken, hasLength(3));
    await meeting.pass(const Duration(minutes: 2), milliseconds: 1000);
    meeting.there.add([stockItem('something new')]);
    await meeting.pass(const Duration(seconds: 2), milliseconds: 1);
    expect(meeting.there.files.has('photo'), isTrue);
    expect(meeting.refusals, isEmpty);
    await meeting.end();
  });

  for (final (name, here, there) in <(String, Supplies?, Supplies?)>[
    (
      'the battery of the phone that has it is low',
      (battery: SupplyLevel.low, space: null),
      null,
    ),
    (
      'the battery of the phone that wants it is low',
      null,
      (battery: SupplyLevel.low, space: SupplyLevel.enough),
    ),
    (
      'the phone that wants it is almost full',
      null,
      (battery: SupplyLevel.enough, space: SupplyLevel.low),
    ),
  ]) {
    testWidgets('a photo waits while $name, and text goes on', (tester) async {
      final meeting = _Meeting(tester);
      final photo = _file(_piece);
      meeting.here.files.place('photo', photo, isHere: true);
      meeting.there.files.place('photo', photo);
      meeting.suppliesHere = here ?? _Meeting._enough;
      meeting.suppliesThere = there ?? _Meeting._enough;
      meeting.here.add([stockItem('report')]);
      await meeting.meet();
      await meeting.pass(const Duration(minutes: 2), milliseconds: 100);
      expect(meeting.there.taken, ['report']);
      expect(meeting.here.files.given, 0);

      // It is charged, or somebody made space.
      meeting.suppliesHere = _Meeting._enough;
      meeting.suppliesThere = _Meeting._enough;
      await meeting.pass(const Duration(seconds: 35), milliseconds: 10);
      expect(meeting.there.files.has('photo'), isTrue);
      await meeting.end();
    });
  }

  testWidgets('a phone that gets a low battery ends its piece and stops', (
    tester,
  ) async {
    final meeting = _Meeting(tester);
    final video = _file(8 * _piece);
    meeting.here.files.place('video', video, isHere: true);
    meeting.there.files.place('video', video);
    await meeting.meet(bytesPerSecond: 20000);
    await meeting.pass(const Duration(seconds: 20));
    meeting.suppliesHere = (battery: SupplyLevel.low, space: null);
    await meeting.pass(const Duration(seconds: 45));
    final taken = meeting.there.files.taken.length;
    expect(taken, inInclusiveRange(1, 6));
    expect(meeting.here.files.given, taken * _piece);
    await meeting.pass(const Duration(minutes: 1));
    expect(meeting.there.files.taken, hasLength(taken));

    meeting.suppliesHere = _Meeting._enough;
    await meeting.pass(const Duration(minutes: 3));
    expect(meeting.there.files.has('video'), isTrue);
    expect(meeting.here.files.given, video.length);
    await meeting.end();
  });

  testWidgets('says nothing about files to a phone that takes none', (
    tester,
  ) async {
    final meeting = _Meeting(tester);
    final photo = _file(10);
    meeting.here.files.place('photo', photo, isHere: true);
    meeting.there.files.place('photo', photo);
    await meeting.meet(
      second: PhoneCapabilities(
        messageVersions: takesAll.messageVersions,
        takes: takesAll.takes,
        maxMessageBytes: takesAll.maxMessageBytes,
        maxChunkBytes: 0,
      ),
    );
    await meeting.pass(const Duration(seconds: 2));
    expect(meeting.a.said, isEmpty);
    await meeting.end();
  });

  testWidgets('two phones give one file together, each piece once', (
    tester,
  ) async {
    final meeting = _Meeting(tester);
    final other = _Meeting(tester);
    final video = _file(6 * _piece);
    meeting.here.files.place('video', video, isHere: true);
    other.here.files.place('video', video, isHere: true);
    meeting.there.files.place('video', video);
    await meeting.meet(bytesPerSecond: 100000);
    // The second phone of both meetings is the same one.
    final (c, d) = await pairPhones(bytesPerSecond: 100000, name: 'other');
    other.exchanges[0].run(c.phone).ignore();
    meeting.exchanges[1].run(d.phone).ignore();
    await meeting.pass(const Duration(seconds: 40));
    expect(meeting.there.files.has('video'), isTrue);
    expect(meeting.there.files.taken, [
      for (var i = 0; i < 6; i++) ('video', i),
    ]);
    c.phone.talk.close();
    d.phone.talk.close();
    await meeting.end();
    for (final exchange in other.exchanges) {
      exchange.dispose();
    }
  });

  testWidgets('a silent phone does not keep the file from others', (
    tester,
  ) async {
    final meeting = _Meeting(tester);
    final photo = _file(100);
    // It says that it has the photo, and never gives it.
    meeting.there.files.place('photo', photo);
    final (silent, end) = await pairPhones();
    meeting.exchanges[1].run(end.phone).ignore();
    final id = shortIdOf(
      fingerprint: await silent.phone.talk.fingerprint,
      keyId: 'key',
      messageId: 'photo',
    );
    await silent.phone.talk.tell(FilesMessage({id: 1}).encode());
    await meeting.pass(const Duration(seconds: 1));
    expect(end.said.last['type'], FetchMessage.type);

    meeting.here.files.place('photo', photo, isHere: true);
    final (c, d) = await pairPhones(name: 'honest');
    meeting.exchanges[0].run(c.phone).ignore();
    meeting.exchanges[1].run(d.phone).ignore();
    await meeting.pass(const Duration(seconds: 30));
    expect(meeting.there.files.has('photo'), isFalse);
    await meeting.pass(const Duration(seconds: 15));
    expect(meeting.there.files.has('photo'), isTrue);

    // The answer comes too late, and does no harm.
    await silent.phone.talk.tell(
      FilePart(id: id, from: 0, data: photo).encode(),
    );
    await meeting.pass(const Duration(seconds: 1));
    for (final phone in [silent, end, c, d]) {
      phone.phone.talk.close();
    }
    for (final exchange in meeting.exchanges) {
      exchange.dispose();
    }
  });

  testWidgets('one phone gets the same file only a few times', (tester) async {
    final meeting = _Meeting(tester);
    meeting.here.files.place('photo', _file(100), isHere: true);
    final (end, stranger) = await pairPhones();
    meeting.exchanges[0].run(end.phone).ignore();
    await meeting.pass(const Duration(milliseconds: 500));
    final id = (end.said.single['pieces']! as Map).keys.single as String;
    for (var i = 0; i < 10; i++) {
      await stranger.phone.talk.tell(
        FetchMessage(id, from: 0, length: 100).encode(),
      );
      await meeting.pass(const Duration(milliseconds: 100));
    }
    expect(meeting.here.files.given, 400);
    // It hears that, and is not told about the file again.
    expect([
      for (final message in end.said.skip(1)) message['type'],
    ], List.filled(6, WaitMessage.type));
    end.phone.talk.close();
    stranger.phone.talk.close();
    await meeting.pass(const Duration(milliseconds: 50));
    for (final exchange in meeting.exchanges) {
      exchange.dispose();
    }
  });

  group('ends the conversation with a phone that', () {
    Future<List<Refusal>> after(
      WidgetTester tester,
      List<int> Function(String id) text,
    ) async {
      final meeting = _Meeting(tester);
      meeting.here.files.place('photo', _file(2 * _piece), isHere: true);
      final (end, stranger) = await pairPhones();
      final refusals = <Refusal>[];
      meeting.exchanges[0].run(end.phone).catchError((Object error) {
        refusals.add((error as RefusedException).reason);
      }).ignore();
      await meeting.pass(const Duration(milliseconds: 500));
      final id = (end.said.single['pieces']! as Map).keys.single as String;
      await stranger.phone.talk.tell(text(id));
      await meeting.pass(const Duration(milliseconds: 500));
      end.phone.talk.close();
      stranger.phone.talk.close();
      await meeting.pass(const Duration(milliseconds: 50));
      for (final exchange in meeting.exchanges) {
        exchange.dispose();
      }
      return refusals;
    }

    for (final (name, text) in <(String, List<int> Function(String))>[
      (
        'asks for a file that nobody has',
        (_) => const FetchMessage('aaaaaaaa', from: 0, length: 1).encode(),
      ),
      (
        'asks for parts of two pieces at once',
        (id) => FetchMessage(id, from: _piece - 1, length: 2).encode(),
      ),
      (
        'asks for more than a phone can read',
        (id) =>
            FetchMessage(id, from: 0, length: FilePart.mostBytes + 1).encode(),
      ),
      (
        'gives what nobody asked for',
        (id) => FilePart(id: id, from: 0, data: Uint8List(10)).encode(),
      ),
    ]) {
      testWidgets(name, (tester) async {
        expect(await after(tester, text), [Refusal.otherVersion]);
      });
    }

    testWidgets('but not when the file has no such place', (tester) async {
      expect(
        await after(
          tester,
          (id) => FetchMessage(id, from: 9 * _piece, length: 5).encode(),
        ),
        [Refusal.silent],
      );
    });
  });
}
