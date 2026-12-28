import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/device/supply_level.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/protocol/phone_capabilities.dart';
import 'package:rescue/core/security/device_identity.dart';
import 'package:rescue/core/security/session_proof.dart';
import 'package:rescue/features/mesh_status/domain/known_phones.dart';
import 'package:rescue/features/mesh_status/domain/phone_handshake.dart';

import '../../support/fake_secure_sessions.dart';
import '../../support/memory_secure_store.dart';

typedef Change = Uint8List Function(int number, Uint8List frame);

/// One phone, with its own device key.
class Phone {
  Phone(String name, {String network = 'test'})
    : identities = SecureStorageDeviceIdentityRepository(
        store: MemorySecureStore(),
      ),
      sessions = FakeSecureSessions(name) {
    handshake = PhoneHandshake(
      sessions: sessions,
      prover: SessionProver(identities),
      network: network,
      isBlocked: (deviceId) async => blocked.contains(deviceId),
      readCapabilities: () async {
        readings++;
        return capabilities;
      },
    );
  }

  final DeviceIdentityRepository identities;
  final FakeSecureSessions sessions;
  final blocked = <String>{};
  PhoneCapabilities capabilities = const PhoneCapabilities.ofThisVersion(
    battery: SupplyLevel.enough,
  );
  int readings = 0;
  late final PhoneHandshake handshake;
  final heard = StreamController<Uint8List>();
  final sent = <Uint8List>[];

  Future<String> get deviceId async =>
      (await identities.loadOrCreate()).deviceId;

  /// The proven phone, or why it was turned away.
  Future<Object> meet(
    Phone other, {
    required bool isFirst,
    Change change = _keep,
  }) async {
    try {
      return await handshake.run(
        isFirst: isFirst,
        frames: heard.stream,
        send: (frame) async {
          sent.add(frame);
          other.heard.add(change(sent.length, frame));
        },
      );
    } on RefusedException catch (error) {
      // The other phone notices that this one is gone.
      unawaited(other.heard.close());
      return error.reason;
    }
  }

  static Uint8List _keep(int number, Uint8List frame) => frame;
}

Future<(Object, Object)> meet(
  Phone first,
  Phone second, {
  Change changeFirst = Phone._keep,
  Change changeSecond = Phone._keep,
}) => (
  first.meet(second, isFirst: true, change: changeFirst),
  second.meet(first, isFirst: false, change: changeSecond),
).wait;

void main() {
  late Phone a;
  late Phone b;

  setUp(() {
    a = Phone('a');
    b = Phone('b');
  });

  test('both phones know the device of the other one, and show the same '
      'number', () async {
    final (first, second) = await meet(a, b);
    first as ProvenPhone;
    second as ProvenPhone;
    expect(first.device.deviceId, await b.deviceId);
    expect(second.device.deviceId, await a.deviceId);
    expect(first.code, matches(RegExp(r'^\d{6}$')));
    expect(second.code, first.code);
    expect((a.sessions.stillOpen, b.sessions.stillOpen), (1, 1));

    // The next conversation has another number.
    final (again, _) = await meet(
      Phone('a')..sessions.opened.addAll(a.sessions.opened),
      Phone('b'),
    );
    expect((again as ProvenPhone).code, isNot(first.code));
  });

  test('the first message says only the version and a new key', () async {
    await meet(a, b);
    final first = a.sent.first;
    expect(first.first, PhoneHandshake.version);
    // The rest of the fake message is its hash.
    expect(first.sublist(1, 33), a.sessions.opened.single.ownKey);
    expect(first, hasLength(1 + 32 + 32));
  });

  test('a phone in the middle leads to different numbers', () async {
    // It talks to both with a device key of its own.
    final middleForA = Phone('m1');
    final middleForB = Phone('m2');
    final (first, _) = await meet(a, middleForA);
    final (_, second) = await meet(middleForB, b);
    expect((first as ProvenPhone).code, isNot((second as ProvenPhone).code));
  });

  for (final number in [1, 2]) {
    test('a change in message $number of the first phone is noticed', () async {
      final (_, second) = await meet(
        a,
        b,
        changeFirst: (count, frame) =>
            count == number ? (frame..[40] ^= 1) : frame,
      );
      expect(second, Refusal.notProven);
      expect(b.sessions.stillOpen, 0);
      expect(a.sessions.stillOpen, 0);
    });

    test('a change in message $number of the other phone is noticed', () async {
      final (first, _) = await meet(
        a,
        b,
        changeSecond: (count, frame) =>
            count == number ? (frame..[40] ^= 1) : frame,
      );
      expect(first, Refusal.notProven);
      expect(a.sessions.stillOpen, 0);
    });
  }

  test('a proof for another conversation does not help', () async {
    // B says what a third phone proved, together with its own key.
    final stolen = _StolenProof(await _proofOf(Phone('c')));
    final thief = PhoneHandshake(
      sessions: b.sessions,
      prover: stolen,
      network: 'test',
      isBlocked: (_) async => false,
      readCapabilities: () async => const PhoneCapabilities.ofThisVersion(),
    );
    final first = a.meet(b, isFirst: true);
    unawaited(
      thief
          .run(
            isFirst: false,
            frames: b.heard.stream,
            send: (frame) async => a.heard.add(frame),
          )
          .then<void>((_) {}, onError: (_) {}),
    );
    expect(await first, Refusal.notProven);
  });

  test('a phone does not accept its own proof', () async {
    final mirror = Phone('mirror');
    final own = PhoneHandshake(
      sessions: mirror.sessions,
      prover: SessionProver(a.identities),
      network: 'test',
      isBlocked: (_) async => false,
      readCapabilities: () async => const PhoneCapabilities.ofThisVersion(),
    );
    final first = a.meet(mirror, isFirst: true);
    unawaited(
      own
          .run(
            isFirst: false,
            frames: mirror.heard.stream,
            send: (frame) async => a.heard.add(frame),
          )
          .then<void>((_) {}, onError: (_) {}),
    );
    expect(await first, Refusal.notProven);
  });

  test('a phone that breaks its promise is turned away', () async {
    // The last message has another number than the one that was promised.
    final answer = a.meet(b, isFirst: true);
    final session = await b.sessions.open(isFirst: false, binding: _binding);
    final frames = StreamIterator(b.heard.stream);
    await frames.moveNext();
    await session.read(frames.current.sublist(1));
    final proof = await SessionProver(b.identities).prove(session.ownKey);
    a.heard.add(_frame(await session.write([...proof, ...List.filled(32, 7)])));
    await frames.moveNext();
    await session.read(frames.current.sublist(1));
    a.heard.add(_frame(await session.write(List.filled(32, 9))));
    expect(await answer, Refusal.notProven);
  });

  test('a blocked device is turned away, whoever is first', () async {
    b.blocked.add(await a.deviceId);
    expect((await meet(a, b)).$2, Refusal.blocked);

    a = Phone('a');
    b = Phone('b');
    a.blocked.add(await b.deviceId);
    expect((await meet(a, b)).$1, Refusal.blocked);
    // The first phone did not say who it is.
    expect(a.sent, hasLength(1));
    expect(a.readings, 0);
  });

  test(
    'phones of an exercise and of real use do not understand each other',
    () async {
      final (_, second) = await meet(a, Phone('b', network: 'exercise'));
      expect(second, Refusal.notProven);
    },
  );

  test('both phones learn that they have different versions', () async {
    final newer = a.meet(
      b,
      isFirst: true,
      change: (_, frame) => frame..[0] = 2,
    );
    expect(await b.meet(a, isFirst: false), Refusal.otherVersion);
    // The newer phone gets the version of the other one, and nothing else.
    expect(b.sent, [
      [PhoneHandshake.version],
    ]);
    await newer;

    final answered = Phone('c');
    final first = answered.meet(Phone('d'), isFirst: true);
    answered.heard.add(Uint8List.fromList(const [9]));
    expect(await first, Refusal.otherVersion);
    expect(answered.sent, hasLength(1));
  });

  test('both phones say what they can do, but only after the proof', () async {
    b.capabilities = const PhoneCapabilities(
      messageVersions: {envelopeSchemaVersion, 'rescuemesh.next.v2'},
      takes: {PayloadType.sosCreated},
      maxMessageBytes: 4096,
      maxChunkBytes: 100000,
      battery: SupplyLevel.low,
      space: SupplyLevel.critical,
    );
    final (first, second) = await meet(a, b);
    first as ProvenPhone;
    expect(first.capabilities.encode(), b.capabilities.encode());
    second as ProvenPhone;
    expect(second.capabilities.encode(), a.capabilities.encode());
    expect((a.sent.length, b.sent.length), (3, PhoneHandshake.messages));

    // Somebody who breaks the proof learns nothing about this phone.
    final c = Phone('c');
    await meet(c, Phone('d'), changeSecond: (count, frame) => frame..[40] ^= 1);
    expect(c.readings, 0);
  });

  test('phones without a common message version part, and know why', () async {
    b.capabilities = const PhoneCapabilities(
      messageVersions: {'rescuemesh.message-envelope.v2'},
      takes: {},
      maxMessageBytes: 16384,
      maxChunkBytes: 0,
    );
    expect(await meet(a, b), (Refusal.otherVersion, Refusal.otherVersion));
    expect((a.sessions.stillOpen, b.sessions.stillOpen), (0, 0));
  });

  test('a proven phone that says nonsense has another version', () async {
    for (final nonsense in ['', '{}', '[1]', '{"type":"other.v1"}']) {
      final c = Phone('c');
      final d = Phone('d');
      d.capabilities = _Nonsense(nonsense);
      final (first, _) = await meet(c, d);
      expect(first, Refusal.otherVersion, reason: nonsense);
    }
    // Refused before it is read.
    b.capabilities = _Nonsense('x' * 3000);
    expect((await meet(a, b)).$1, Refusal.notProven);
  });

  test('nonsense is refused before it is unpacked', () async {
    for (final nonsense in [
      Uint8List(0),
      Uint8List.fromList([1]),
      Uint8List.fromList([1, ...List.filled(20, 5)]),
      Uint8List.fromList([1, ...List.filled(30000, 5)]),
    ]) {
      final phone = Phone('p');
      final answer = phone.meet(Phone('x'), isFirst: false);
      phone.heard.add(nonsense);
      expect(await answer, Refusal.notProven, reason: '${nonsense.length}');
      expect(phone.sent, isEmpty);
    }
  });

  test('says when this phone cannot protect the connection', () async {
    a.sessions.isBroken = true;
    expect(await a.meet(b, isFirst: true), Refusal.failed);
  });
}

final _binding = utf8.encode('RescueMesh session 1, test');

Uint8List _frame(List<int> message) => Uint8List.fromList([1, ...message]);

Future<Uint8List> _proofOf(Phone phone) async {
  final session = await phone.sessions.open(isFirst: true, binding: _binding);
  return SessionProver(phone.identities).prove(session.ownKey);
}

class _Nonsense extends PhoneCapabilities {
  _Nonsense(this._text) : super.ofThisVersion();

  final String _text;

  @override
  List<int> encode() => utf8.encode(_text);
}

class _StolenProof implements SessionProver {
  _StolenProof(this._proof);

  final Uint8List _proof;

  @override
  Future<Uint8List> prove(List<int> sessionKey) async => _proof;

  @override
  Future<DeviceIdentity?> check(
    Uint8List proof, {
    required List<int> sessionKey,
    required DateTime now,
  }) async => null;
}
