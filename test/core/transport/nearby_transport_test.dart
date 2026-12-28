import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rescue_mesh_transport/nearby_transport.dart';

void main() {
  const channel = MethodChannel('org.rescuemesh.transport');
  const transport = NearbyTransport();

  void answer(Future<Object?>? Function(MethodCall call)? handler) =>
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
          .setMockMethodCallHandler(channel, handler);
  tearDown(() => answer(null));

  test('understands every state that the bridge sends', () async {
    for (final state in TransportState.values) {
      answer((_) async => {'state': state.name, 'asksForLocation': true});
      for (final reading in [
        await transport.read(),
        await transport.askPermission(),
      ]) {
        expect(reading!.state, state);
        expect(reading.asksForLocation, isTrue);
      }
    }
  });

  test('claims nothing about a state that it does not know', () async {
    answer((_) async => {'state': 'somethingNew'});
    expect(await transport.read(), isNull);
  });

  const settings = SearchSettings(network: 'n', name: 'a', isLowPower: true);

  test('tells the bridge what to do', () async {
    final calls = <(String, Object?)>[];
    answer((call) async {
      calls.add((call.method, call.arguments));
      return call.method == 'keepWorking' ? true : null;
    });
    expect(await transport.startSearch(settings), isNull);
    await transport.connect('p');
    await transport.accept('p');
    await transport.reject('p');
    await transport.disconnect('p');
    await transport.stopSearch();
    expect(
      await transport.keepWorking(
        const BackgroundNotice(channel: 'c', title: 't', text: 'x'),
      ),
      isTrue,
    );
    expect(await transport.keepWorking(null), isTrue);
    expect(
      calls,
      [
            ('startSearch', {'network': 'n', 'name': 'a', 'isLowPower': true}),
            ('connect', 'p'),
            ('accept', 'p'),
            ('reject', 'p'),
            ('disconnect', 'p'),
            ('stopSearch', null),
            ('keepWorking', {'channel': 'c', 'title': 't', 'text': 'x'}),
            ('keepWorking', null),
          ]
          .map(
            (call) => isA<(String, Object?)>()
                .having((it) => it.$1, 'method', call.$1)
                .having((it) => it.$2, 'arguments', call.$2),
          )
          .toList(),
    );
  });

  test('gives the number of a problem', () async {
    answer((_) async => 8038);
    expect(await transport.startSearch(settings), 8038);
  });

  test('understands every event of the bridge', () async {
    final events = <TransportEvent>[];
    final listening = transport.events.listen(events.add);
    addTearDown(listening.cancel);
    for (final (method, arguments) in [
      ('changed', <String, Object>{}),
      ('found', {'peer': 'p', 'name': 'a'}),
      ('lost', {'peer': 'p'}),
      ('asks', {'peer': 'p', 'name': 'b'}),
      ('connected', {'peer': 'p'}),
      ('failed', {'peer': 'p'}),
      ('left', {'peer': 'p'}),
      (
        'wrote',
        {
          'peer': 'p',
          'data': Uint8List.fromList([1, 2]),
        },
      ),
      ('somethingNew', {'peer': 'p'}),
    ]) {
      await TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
          .handlePlatformMessage(
            channel.name,
            channel.codec.encodeMethodCall(MethodCall(method, arguments)),
            null,
          );
    }
    await pumpEventQueue();
    expect(events, [
      isA<TransportChanged>(),
      isA<PeerFound>().having((it) => it.name, 'name', 'a'),
      isA<PeerLost>(),
      isA<PeerAsks>().having((it) => it.name, 'name', 'b'),
      isA<PeerConnected>(),
      isA<ConnectionFailed>(),
      isA<PeerLeft>(),
      isA<PeerWrote>().having((it) => it.data, 'data', [1, 2]),
    ]);
    expect(events.whereType<PeerEvent>().map((it) => it.peer).toSet(), {'p'});
  });

  test('does not throw on a phone without the bridge', () async {
    Future<void> expectNoClaim() async {
      expect(await transport.read(), isNull);
      expect(await transport.askPermission(), isNull);
      expect(await transport.askForBluetooth(), isFalse);
      expect(await transport.startSearch(settings), isNotNull);
      expect(await transport.keepWorking(null), isFalse);
      await transport.stopSearch();
      await transport.connect('p');
    }

    await expectNoClaim();
    answer((_) async => throw PlatformException(code: 'broken'));
    await expectNoClaim();
  });
}
