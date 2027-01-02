import 'dart:io';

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
  final answers = <String, Object?>{};

  setUp(() {
    calls = [];
    answers.clear();
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add([call.method, call.arguments]);
      if (answers[call.method] case final Exception error) throw error;
      return answers.containsKey(call.method) ? answers[call.method] : true;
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

  group('the position', () {
    test('is what Android says, and nothing else', () async {
      const known = {
        'latitude': 9.0123456,
        'longitude': 38.7612345,
        'accuracyMeters': 17.6,
        'ageMilliseconds': 240000,
        'isSatellite': true,
      };
      answers.addAll({
        'read': {'position': 'onlyRoughly'},
        'positionAccess': 'off',
        'askForPosition': 'blocked',
        'lastPositions': [known],
      });
      expect((await device.read()).position, PositionAccess.onlyRoughly);
      expect(await device.positionAccess(), PositionAccess.off);
      expect(await device.askForPosition(), PositionAccess.blocked);
      expect(await device.lastPositions(), [
        (
          latitude: 9.0123456,
          longitude: 38.7612345,
          accuracyMeters: 17.6,
          age: const Duration(minutes: 4),
          isSatellite: true,
        ),
      ]);
    });

    test('is missing when the Android part has a problem', () async {
      for (final problem in [PlatformException(code: 'error'), null]) {
        for (final method in [
          'positionAccess',
          'askForPosition',
          'lastPositions',
        ]) {
          answers[method] = problem;
        }
        expect(await device.positionAccess(), PositionAccess.missing);
        expect(await device.askForPosition(), PositionAccess.missing);
        expect(await device.lastPositions(), isEmpty);
      }
    });

    test('has the same names on both sides', () {
      final kotlin = File(
        'packages/rescue_device/android/src/main/kotlin/org/rescuemesh/device/'
        'Positions.kt',
      ).readAsStringSync();
      for (final access in PositionAccess.values) {
        expect(kotlin, contains('"${access.name}"'));
      }
    });

    test('is for an app on the screen only', () {
      for (final path in [
        'android/app/src/main/AndroidManifest.xml',
        for (final package in Directory('packages').listSync())
          '${package.path}/android/src/main/AndroidManifest.xml',
      ]) {
        final file = File(path);
        if (!file.existsSync()) continue;
        final manifest = file.readAsStringSync();
        expect(
          manifest,
          isNot(matches(RegExp('foregroundServiceType="[^"]*location'))),
        );
        for (final permission in RegExp(
          '<uses-permission[^>]*LOCATION[^>]*>',
        ).allMatches(manifest).map((it) => it[0]!)) {
          expect(
            permission,
            anyOf(
              contains('.ACCESS_COARSE_LOCATION"'),
              contains('.ACCESS_FINE_LOCATION"'),
              contains('tools:node="remove"'),
            ),
            reason: path,
          );
        }
      }
      // A library can bring its own permission. The app takes it away again.
      final app = File(
        'android/app/src/main/AndroidManifest.xml',
      ).readAsStringSync();
      for (final name in [
        'ACCESS_BACKGROUND_LOCATION',
        'FOREGROUND_SERVICE_LOCATION',
      ]) {
        expect(app, contains('.$name" tools:node="remove"'));
      }
    });
  });

  test('needs no Android part', () async {
    messenger.setMockMethodCallHandler(channel, null);
    await device.planWork(null);
    await device.endWorkWithoutScreen();
    await device.takeWork((_) async => null, onStop: () {}, hasScreen: true);
  });
}
