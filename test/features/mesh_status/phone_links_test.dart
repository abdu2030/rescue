import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/protocol/phone_capabilities.dart';
import 'package:rescue/core/security/device_identity.dart';
import 'package:rescue/features/mesh_status/domain/known_phones.dart';
import 'package:rescue/features/mesh_status/domain/phone_handshake.dart';
import 'package:rescue/features/mesh_status/domain/phone_links.dart';
import 'package:rescue/features/mesh_status/domain/phone_talk.dart';
import 'package:rescue_mesh_transport/mesh_transport.dart';

import '../../support/fake_mesh_transport.dart';
import '../../support/fake_secure_sessions.dart';

/// Timers need the pretended time of a widget test.
void main() {
  late FakeMeshTransport radio;
  late PhoneLinks links;
  late List<Refusal> refusals;
  late FakeSecureSessions sessions;

  /// The device that proves itself next.
  late String device;

  /// Replaces a proof that works at once.
  Prove? prove;

  /// Replaces a conversation that never ends.
  Converse? converse;

  Future<ProvenPhone> proof(String deviceId) async => ProvenPhone(
    device: DeviceIdentity(
      deviceId: deviceId,
      keyId: '',
      publicKey: '',
      publicKeyFingerprint: '',
      createdAt: DateTime(2026),
    ),
    code: '123456',
    capabilities: const PhoneCapabilities.ofThisVersion(),
    talk: PhoneTalk(
      session: await sessions.open(isFirst: true, binding: const []),
      frames: FrameQueue(),
      send: (_) async {},
    ),
  );

  void begin() {
    radio = FakeMeshTransport();
    refusals = [];
    sessions = FakeSecureSessions('own');
    prove = null;
    converse = null;
    links = PhoneLinks(
      transport: radio,
      name: 'm',
      prove: ({required isFirst, required frames, required send}) =>
          prove?.call(isFirst: isFirst, frames: frames, send: send) ??
          proof(device),
      converse: (phone) => converse?.call(phone) ?? Completer<void>().future,
      onProven: (_) {},
      onRefused: refusals.add,
      onChange: () {},
    );
    addTearDown(links.dispose);
  }

  /// Found by this phone, which asks at once when its own name "m" is greater.
  void find(String phone) => links.handle(PeerFound(phone, name: phone));

  Future<void> settle() async {
    for (var i = 0; i < 10; i++) {
      await null;
    }
  }

  Future<void> connect(String phone, {String? from}) async {
    device = 'device $phone';
    links
      ..handle(PeerAsks(from ?? phone, name: phone))
      ..handle(PeerConnected(from ?? phone));
    await settle();
  }

  List<String> takeCalls() {
    final calls = List.of(radio.calls);
    radio.calls.clear();
    return calls;
  }

  testWidgets('only one of two phones asks', (tester) async {
    begin();
    find('a');
    expect(takeCalls(), ['connect a']);
    await connect('a');
    expect(takeCalls(), ['accept a']);
    expect(links.proven.length, 1);

    // The other phone has the greater name, so it should ask.
    find('z');
    expect(takeCalls(), isEmpty);
    expect(links.waiting, 1);
    await connect('z');
    expect(takeCalls(), ['accept z']);
    await tester.pump(PhoneLinks.patience);
    expect(takeCalls(), isEmpty);
    expect(links.proven.length, 2);
    expect(links.waiting, 0);
  });

  testWidgets('asks itself when the other phone stays silent', (tester) async {
    begin();
    find('z');
    await tester.pump(PhoneLinks.patience);
    expect(takeCalls(), ['connect z']);
  });

  testWidgets('a fourth phone waits, and the longest waiting is next', (
    tester,
  ) async {
    begin();
    ['a', 'b', 'c', 'd', 'e'].forEach(find);
    // The radio makes only one attempt at a time.
    expect(takeCalls(), ['connect a']);
    await connect('a');
    expect(takeCalls(), ['accept a', 'connect b']);
    await connect('b');
    await connect('c');
    expect(links.proven.length, PhoneLinks.most);
    expect(links.waiting, 2);

    // It asks although there is no place, and does not lose its turn by that.
    takeCalls();
    links
      ..handle(const PeerAsks('d', name: 'd'))
      ..handle(const ConnectionFailed('d'));
    expect(takeCalls(), ['reject d']);

    links.handle(const PeerLeft('b'));
    expect(takeCalls(), ['connect d']);
    await connect('d');
    links.handle(const PeerLeft('a'));
    expect(takeCalls(), ['accept d', 'connect e']);
  });

  testWidgets('a phone with nothing more to say makes place for the next', (
    tester,
  ) async {
    begin();
    for (final phone in ['a', 'b', 'c']) {
      await connect(phone);
    }
    await tester.pump(PhoneLinks.quietLimit * 0.6);
    // One of them is still busy.
    links.handle(PeerWrote('a', Uint8List(1)));
    await tester.pump(PhoneLinks.quietLimit * 0.6);
    expect(links.proven, hasLength(3));

    radio.calls.clear();
    find('d');
    await settle();
    expect(radio.calls, ['disconnect b', 'connect d']);
    expect(links.proven, hasLength(2));
    links.handle(const ConnectionFailed('d'));

    // The same when the other phone asks. Now "a" was quiet for long enough.
    await connect('e');
    await tester.pump(PhoneLinks.quietLimit * 0.5);
    links.handle(const PeerAsks('f', name: 'f'));
    await settle();
    expect(radio.calls, containsAllInOrder(['disconnect a', 'accept f']));
    links.dispose();
  });

  testWidgets('a long video makes place for the next phone too', (
    tester,
  ) async {
    begin();
    for (final phone in ['a', 'b', 'c']) {
      await connect(phone);
    }
    links.proven
            .singleWhere((phone) => phone.device.deviceId == 'device b')
            .talk
            .isAboutFiles =
        true;
    // All three talk all the time, and one of them only about a file.
    for (var i = 0; i < 3; i++) {
      await tester.pump(PhoneLinks.quietLimit * 0.4);
      for (final phone in ['a', 'b', 'c']) {
        links.handle(PeerWrote(phone, Uint8List(1)));
      }
    }
    radio.calls.clear();
    find('d');
    await settle();
    expect(radio.calls, ['disconnect b', 'connect d']);
    links.dispose();
  });

  testWidgets('a phone that asks from another address is the same phone', (
    tester,
  ) async {
    begin();
    // It asks before this phone finds it, as two real phones did.
    await connect('z', from: 'z2');
    find('z');
    expect(links.proven.length, 1);
    expect(links.waiting, 0);
    await tester.pump(PhoneLinks.longestPause);
    expect(takeCalls(), ['accept z2']);

    // It cannot take a second place.
    links.handle(const PeerAsks('z3', name: 'z'));
    expect(takeCalls(), ['reject z3']);

    links.handle(const PeerLeft('z2'));
    expect(links.proven.length, 0);
    expect(links.waiting, 1);
    // Its other address is as old as the one that it left.
    await tester.pump(const Duration(seconds: 50));
    expect(takeCalls(), isEmpty);
    links.handle(const PeerLost('z'));
    expect(links.waiting, 0);
  });

  testWidgets('one attempt goes on when both ask at the same moment', (
    tester,
  ) async {
    begin();
    // The name of this phone is greater, so its own attempt goes on.
    find('a');
    links.handle(const PeerAsks('a2', name: 'a'));
    expect(takeCalls(), ['connect a', 'reject a2']);
    await connect('a');
    expect(takeCalls(), ['accept a']);

    // The other phone sees the same names and decides the same.
    find('z');
    await tester.pump(PhoneLinks.patience);
    await connect('z', from: 'z2');
    expect(takeCalls(), ['connect z', 'disconnect z', 'accept z2']);
    links.handle(const ConnectionFailed('z'));
    expect(links.proven.length, 2);
  });

  testWidgets('waits longer after every failure', (tester) async {
    begin();
    find('a');
    for (final seconds in [20, 40, 60, 60]) {
      expect(takeCalls(), ['connect a']);
      links.handle(const ConnectionFailed('a'));
      // Found once more, it does not come earlier.
      find('a');
      await tester.pump(Duration(seconds: seconds - 1));
      expect(takeCalls(), isEmpty, reason: 'before $seconds seconds');
      await tester.pump(const Duration(seconds: 1));
    }
  });

  testWidgets('a phone that never answers does not keep a place', (
    tester,
  ) async {
    begin();
    ['c', 'd'].forEach(find);
    expect(takeCalls(), ['connect c']);
    await tester.pump(PhoneLinks.answerLimit);
    expect(takeCalls(), ['disconnect c', 'connect d']);
    for (final phone in ['d', 'a', 'b']) {
      await connect(phone);
    }
    takeCalls();

    // Its answer comes too late.
    links.handle(const PeerConnected('c'));
    expect(takeCalls(), ['disconnect c']);
    expect(links.proven.length, 3);
  });

  testWidgets('does not ask a phone that left at its old address', (
    tester,
  ) async {
    begin();
    find('a');
    await connect('a');
    takeCalls();
    links.handle(const PeerLeft('a'));
    await tester.pump(const Duration(seconds: 50));
    expect(takeCalls(), isEmpty);
    // It came back, and has a new address.
    links.handle(const PeerFound('a2', name: 'a'));
    expect(takeCalls(), ['connect a2']);
    await connect('a', from: 'a2');
    // The old address disappears at last.
    links.handle(const PeerLost('a'));
    expect(links.proven.length, 1);
  });

  testWidgets('asks at once when the radio of a phone began again', (
    tester,
  ) async {
    begin();
    for (final (phone, calls, pause) in [
      ('a', ['connect a2'], Duration.zero),
      ('z', ['connect z2'], PhoneLinks.patience),
    ]) {
      find(phone);
      await connect(phone);
      takeCalls();
      // It is here again before this phone knows that it was gone.
      links
        ..handle(PeerFound('${phone}2', name: phone))
        ..handle(PeerLeft(phone));
      await tester.pump(pause);
      expect(takeCalls(), calls);
      await connect(phone, from: '${phone}2');
      takeCalls();

      // This time it left for good.
      links.handle(PeerLeft('${phone}2'));
      await tester.pump(const Duration(seconds: 50));
      expect(takeCalls(), isEmpty);
      links.handle(PeerLost('${phone}2'));
    }
  });

  testWidgets('asks new phones before those that failed', (tester) async {
    begin();
    ['a', 'b'].forEach(find);
    links.handle(const ConnectionFailed('a'));
    expect(takeCalls(), ['connect a', 'connect b']);
    await tester.pump(PhoneLinks.failurePause);
    find('c');
    links.handle(const ConnectionFailed('b'));
    expect(takeCalls(), ['connect c']);
  });

  testWidgets('notices that a phone went away', (tester) async {
    begin();
    find('a');
    await connect('a');
    links.handle(const PeerLost('a'));
    expect(links.proven.length, 1, reason: 'the connection may still work');
    links.handle(const PeerLeft('a'));
    expect(links.proven.length, 0);
    expect(links.waiting, 0);

    find('b');
    links.handle(const PeerLost('b'));
    links.handle(const ConnectionFailed('b'));
    expect(links.waiting, 0);
    takeCalls();
    await tester.pump(PhoneLinks.longestPause);
    expect(takeCalls(), isEmpty);
  });

  testWidgets('a phone that proves nothing loses its place', (tester) async {
    begin();
    final heard = <FrameQueue>[];
    prove = ({required isFirst, required frames, required send}) {
      heard.add(frames);
      return Completer<ProvenPhone>().future;
    };
    for (final phone in ['a', 'b', 'c']) {
      await connect(phone);
    }
    expect(links.proven, isEmpty);
    find('d');
    takeCalls();
    prove = null;
    await tester.pump(PhoneLinks.proofLimit);
    expect(takeCalls(), [
      'disconnect a',
      'connect d',
      'disconnect b',
      'disconnect c',
    ]);
    expect(refusals, [Refusal.silent, Refusal.silent, Refusal.silent]);
    // Nobody waits for more words of it.
    await expectLater(heard.first.next(), throwsA(isA<RefusedException>()));
    await connect('d');
    expect(links.proven, hasLength(1));
  });

  testWidgets('tells why it turned a phone away, and pauses', (tester) async {
    begin();
    prove = ({required isFirst, required frames, required send}) =>
        Future.error(const RefusedException(Refusal.notProven));
    find('a');
    await connect('a');
    expect(refusals, [Refusal.notProven]);
    expect(takeCalls(), ['connect a', 'accept a', 'disconnect a']);
    await tester.pump(PhoneLinks.failurePause * 0.5);
    expect(takeCalls(), isEmpty);
    await tester.pump(PhoneLinks.failurePause * 0.5);
    expect(takeCalls(), ['connect a']);
  });

  testWidgets('forgets a proof that comes too late', (tester) async {
    begin();
    final late = Completer<ProvenPhone>();
    prove = ({required isFirst, required frames, required send}) => late.future;
    await connect('a');
    links.handle(const PeerLeft('a'));
    late.complete(proof('device a'));
    await settle();
    expect(links.proven, isEmpty);
    expect(refusals, isEmpty);
    expect(sessions.stillOpen, 0);
  });

  testWidgets('hears a phone after its proof, and only that one', (
    tester,
  ) async {
    begin();
    late FrameQueue heard;
    prove = ({required isFirst, required frames, required send}) {
      heard = frames;
      return proof(device);
    };
    await connect('a');
    links
      ..handle(PeerWrote('b', Uint8List(5)))
      ..handle(PeerWrote('a', Uint8List(7)));
    expect(await heard.next(), hasLength(7));
  });

  testWidgets('a proven phone that talks nonsense loses its place', (
    tester,
  ) async {
    begin();
    converse = (_) =>
        Future.error(const RefusedException(Refusal.otherVersion));
    find('a');
    await connect('a');
    expect(links.proven, isEmpty);
    expect(refusals, [Refusal.otherVersion]);
    expect(sessions.stillOpen, 0);
    expect(takeCalls(), ['connect a', 'accept a', 'disconnect a']);
  });

  testWidgets('a phone that leaves was not turned away', (tester) async {
    begin();
    final ended = Completer<void>();
    converse = (_) => ended.future;
    await connect('a');
    links.handle(const PeerLeft('a'));
    ended.completeError(const RefusedException(Refusal.silent));
    await settle();
    expect(refusals, isEmpty);
  });

  testWidgets('one device has one place, also after it was restarted', (
    tester,
  ) async {
    begin();
    await connect('a');
    takeCalls();
    device = 'device a';
    links
      ..handle(const PeerAsks('b', name: 'b'))
      ..handle(const PeerConnected('b'));
    await settle();
    expect(takeCalls(), ['accept b', 'disconnect a']);
    expect(links.proven, hasLength(1));
    expect(sessions.stillOpen, 1);
  });

  testWidgets('turns a device away when the person says so', (tester) async {
    begin();
    await connect('a');
    takeCalls();
    links.turnAway('device b');
    expect(links.proven, hasLength(1));
    links.turnAway('device a');
    expect(links.proven, isEmpty);
    expect(takeCalls(), ['disconnect a']);
    expect(sessions.stillOpen, 0);
  });
}
