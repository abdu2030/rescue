import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rescue_mesh_transport/noise_sessions.dart';

void main() {
  const channel = MethodChannel('org.rescuemesh.session');
  const sessions = NoiseSessions();
  final calls = <MethodCall>[];

  void answer(Object? Function(MethodCall call) handler) =>
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            return handler(call);
          });
  setUp(calls.clear);

  test('speaks with the bridge', () async {
    final bytes = Uint8List.fromList([1, 2, 3]);
    answer(
      (call) => switch (call.method) {
        'open' => {'id': 7, 'key': bytes},
        'facts' => {'otherKey': bytes, 'fingerprint': null},
        'close' => null,
        _ => bytes,
      },
    );
    final session = await sessions.open(isFirst: true, binding: [5]);
    expect(session.ownKey, bytes);
    expect(await session.write(const [9]), bytes);
    expect(await session.read(bytes), bytes);
    final facts = await session.facts();
    expect(facts.otherKey, bytes);
    expect(facts.fingerprint, isNull);
    await session.close();
    expect(
      [for (final call in calls) call.method],
      ['open', 'write', 'read', 'facts', 'close'],
    );
    expect(calls.first.arguments, {
      'isFirst': true,
      'binding': [5],
    });
    expect(calls[1].arguments, {
      'id': 7,
      'data': [9],
    });
  });

  test('says when a message is broken', () async {
    answer((call) {
      if (call.method == 'open') return {'id': 1, 'key': Uint8List(32)};
      throw PlatformException(code: 'broken');
    });
    final session = await sessions.open(isFirst: false, binding: const []);
    await expectLater(
      session.read(Uint8List(3)),
      throwsA(isA<SessionBrokenException>()),
    );
  });
}
