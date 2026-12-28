import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/features/mesh_status/domain/phone_links.dart';
import 'package:rescue_mesh_transport/mesh_transport.dart';

import '../../support/fake_mesh_transport.dart';

/// Timers need the pretended time of a widget test.
void main() {
  late FakeMeshTransport radio;
  late PhoneLinks links;

  void begin() {
    radio = FakeMeshTransport();
    links = PhoneLinks(transport: radio, name: 'm', onChange: () {});
    addTearDown(links.dispose);
  }

  /// Found by this phone, which asks at once when its own name "m" is greater.
  void find(String phone) => links.handle(PeerFound(phone, name: phone));

  void connect(String phone, {String? from}) {
    links
      ..handle(PeerAsks(from ?? phone, name: phone))
      ..handle(PeerConnected(from ?? phone));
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
    connect('a');
    expect(takeCalls(), ['accept a']);
    expect(links.connected, 1);

    // The other phone has the greater name, so it should ask.
    find('z');
    expect(takeCalls(), isEmpty);
    expect(links.waiting, 1);
    connect('z');
    expect(takeCalls(), ['accept z']);
    await tester.pump(PhoneLinks.patience);
    expect(takeCalls(), isEmpty);
    expect(links.connected, 2);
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
    connect('a');
    expect(takeCalls(), ['accept a', 'connect b']);
    connect('b');
    connect('c');
    expect(links.connected, PhoneLinks.most);
    expect(links.waiting, 2);

    // It asks although there is no place, and does not lose its turn by that.
    takeCalls();
    links
      ..handle(const PeerAsks('d', name: 'd'))
      ..handle(const ConnectionFailed('d'));
    expect(takeCalls(), ['reject d']);

    links.handle(const PeerLeft('b'));
    expect(takeCalls(), ['connect d']);
    connect('d');
    links.handle(const PeerLeft('a'));
    expect(takeCalls(), ['accept d', 'connect e']);
  });

  testWidgets('a phone that asks from another address is the same phone', (
    tester,
  ) async {
    begin();
    // It asks before this phone finds it, as two real phones did.
    connect('z', from: 'z2');
    find('z');
    expect(links.connected, 1);
    expect(links.waiting, 0);
    await tester.pump(PhoneLinks.longestPause);
    expect(takeCalls(), ['accept z2']);

    // It cannot take a second place.
    links.handle(const PeerAsks('z3', name: 'z'));
    expect(takeCalls(), ['reject z3']);

    links.handle(const PeerLeft('z2'));
    expect(links.connected, 0);
    expect(links.waiting, 1);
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
    connect('a');
    expect(takeCalls(), ['accept a']);

    // The other phone sees the same names and decides the same.
    find('z');
    await tester.pump(PhoneLinks.patience);
    connect('z', from: 'z2');
    expect(takeCalls(), ['connect z', 'disconnect z', 'accept z2']);
    links.handle(const ConnectionFailed('z'));
    expect(links.connected, 2);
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
    ['d', 'a', 'b'].forEach(connect);
    takeCalls();

    // Its answer comes too late.
    links.handle(const PeerConnected('c'));
    expect(takeCalls(), ['disconnect c']);
    expect(links.connected, 3);
  });

  testWidgets('does not ask a phone that left at its old address', (
    tester,
  ) async {
    begin();
    find('a');
    connect('a');
    takeCalls();
    links.handle(const PeerLeft('a'));
    await tester.pump(const Duration(seconds: 50));
    expect(takeCalls(), isEmpty);
    // It came back, and has a new address.
    links.handle(const PeerFound('a2', name: 'a'));
    expect(takeCalls(), ['connect a2']);
    connect('a', from: 'a2');
    // The old address disappears at last.
    links.handle(const PeerLost('a'));
    expect(links.connected, 1);
  });

  testWidgets('asks new phones before those that failed', (tester) async {
    begin();
    ['a', 'b'].forEach(find);
    links.handle(const ConnectionFailed('a'));
    expect(takeCalls(), ['connect a', 'connect b']);
    await tester.pump(PhoneLinks.patience * 2);
    find('c');
    links.handle(const ConnectionFailed('b'));
    expect(takeCalls(), ['connect c']);
  });

  testWidgets('notices that a phone went away', (tester) async {
    begin();
    find('a');
    connect('a');
    links.handle(const PeerLost('a'));
    expect(links.connected, 1, reason: 'the connection may still work');
    links.handle(const PeerLeft('a'));
    expect(links.connected, 0);
    expect(links.waiting, 0);

    find('b');
    links.handle(const PeerLost('b'));
    links.handle(const ConnectionFailed('b'));
    expect(links.waiting, 0);
    takeCalls();
    await tester.pump(PhoneLinks.longestPause);
    expect(takeCalls(), isEmpty);
  });
}
