import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/design_system/components/sos_key.dart';

/// Holds [target] for [time]. By default, that is one picture of the screen
/// longer than needed, because the app notices it with the next picture.
Future<void> holdSos(
  WidgetTester tester,
  Finder target, {
  Duration time = const Duration(milliseconds: 1516),
}) async {
  final finger = await tester.startGesture(tester.getCenter(target));
  await tester.pump();
  await tester.pump(time);
  await finger.up();
  await tester.pump();
}

/// Records what the app asks of Android, and answers with [answer].
List<MethodCall> recordDeviceCalls(
  WidgetTester tester, {
  bool Function()? answer,
}) {
  const channel = MethodChannel('org.rescuemesh.device');
  final calls = <MethodCall>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
    call,
  ) async {
    calls.add(call);
    return answer?.call() ?? true;
  });
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      null,
    ),
  );
  return calls;
}

const testSosWords = SosWords(
  name: 'SOS',
  action: 'Press and hold',
  note: 'It is saved on this phone first.',
  keepHolding: 'Keep holding to save SOS',
  tapAgain: 'Tap again to save SOS',
  tapHint: 'tap hint',
  holdHint: 'hold hint',
);
