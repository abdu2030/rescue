import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rescue_device/rescue_device.dart';

/// The words between the app and its Android part, see `PlannedWork.kt`.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const device = RescueDevice();
  const channel = MethodChannel('org.rescuemesh.device');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<List<Object?>> calls;

  setUp(() {
    calls = [];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add([call.method, call.arguments]);
      return true;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  Future<Object?> androidSays(String method, [Object? arguments]) async {
    Object? answer;
    await messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(MethodCall(method, arguments)),
      (data) => answer = channel.codec.decodeEnvelope(data!),
    );
    return answer;
  }

  test('plans work, or none', () async {
    await device.planWork((
      after: const Duration(seconds: 90),
      isUrgent: true,
      failures: 2,
    ));
    await device.planWork(null);
    await device.endWorkWithoutScreen();
    expect(calls, [
      [
        'planWork',
        {'afterMilliseconds': 90000, 'isUrgent': true, 'failures': 2},
      ],
      ['planWork', null],
      ['endWorkWithoutScreen', null],
    ]);
  });

  test('works when Android asks for it', () async {
    final asked = <int>[];
    var stops = 0;
    await device.takeWork(
      (failures) async {
        asked.add(failures);
        return failures == 0
            ? null
            : (after: Duration.zero, isUrgent: false, failures: failures);
      },
      onStop: () => stops++,
      hasScreen: false,
    );
    expect(calls, [
      ['takeWork', false],
    ]);
    expect(await androidSays('work', 0), isNull);
    expect(await androidSays('work', 3), {
      'afterMilliseconds': 0,
      'isUrgent': false,
      'failures': 3,
    });
    await androidSays('stopWork');
    expect(asked, [0, 3]);
    expect(stops, 1);
  });

  test('needs no Android part', () async {
    messenger.setMockMethodCallHandler(channel, null);
    await device.planWork(null);
    await device.endWorkWithoutScreen();
    await device.takeWork((_) async => null, onStop: () {}, hasScreen: true);
  });
}
