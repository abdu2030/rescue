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

  test('tells a radio that works from one that does not', () async {
    answer((_) async => null);
    expect((await transport.checkRadio()).works, isTrue);
    answer((_) async => 8038);
    expect((await transport.checkRadio()).problem, 8038);
  });

  test('does not throw on a phone without the bridge', () async {
    Future<void> expectNoClaim() async {
      expect(await transport.read(), isNull);
      expect(await transport.askPermission(), isNull);
      expect(await transport.askForBluetooth(), isFalse);
      expect((await transport.checkRadio()).works, isFalse);
    }

    await expectNoClaim();
    answer((_) async => throw PlatformException(code: 'broken'));
    await expectNoClaim();
  });
}
