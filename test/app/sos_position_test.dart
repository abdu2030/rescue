import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/app/app.dart';
import 'package:rescue/design_system/components/sos_key.dart';
import 'package:rescue_device/device_reading.dart';

import '../support/evidence_fakes.dart';
import '../support/fake_positions.dart';
import '../support/fake_rescue_device.dart';
import '../support/guest_app.dart';
import '../support/guest_walk.dart';
import '../support/memory_secure_store.dart';
import '../support/sos_presses.dart';

/// From the choice on the page to what the SOS says, and back to a dark screen.
void main() {
  late FakeSosOutbox sos;
  late FakeRescueDevice device;
  late MemorySecureStore settings;

  setUp(() {
    sos = FakeSosOutbox();
    settings = MemorySecureStore();
    device = FakeRescueDevice();
    device.position
      ..access = PositionAccess.ready
      ..last = [measured(accuracy: 40)];
  });

  /// A new start of the app on the same phone.
  Future<void> start(WidgetTester tester) async {
    usePhone(tester);
    await tester.pumpWidget(
      RescueMeshApp(
        key: UniqueKey(),
        services: guestServices(
          hasSos: false,
          sos: sos,
          settingsStore: settings,
          device: device,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  Future<void> chooseForSos(WidgetTester tester, String choice) async {
    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
    await tap(tester, 'What this phone keeps');
    await tap(tester, 'Your position');
    await tap(tester, choice);
  }

  Future<void> saveSos(WidgetTester tester) async {
    await holdSos(tester, find.byType(SosField));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
  }

  void change(WidgetTester tester, List<AppLifecycleState> states) =>
      states.forEach(tester.binding.handleAppLifecycleStateChanged);

  testWidgets('an SOS says where the person is, when they changed nothing', (
    tester,
  ) async {
    await start(tester);
    await saveSos(tester);

    expect(sos.places.single.position!.accuracyMeters, 40);
    expect(sos.places.single.position!.isRounded, isFalse);
  });

  testWidgets('it says only the area, also after a new start', (tester) async {
    await start(tester);
    await chooseForSos(tester, 'Only the area, about 500\u00a0m');
    await start(tester);
    await saveSos(tester);

    expect(sos.places.single.position!.isRounded, isTrue);
  });

  testWidgets('it says nothing, and the phone does not measure', (
    tester,
  ) async {
    await start(tester);
    await chooseForSos(tester, 'Nothing');
    await start(tester);
    await saveSos(tester);

    expect(sos.places.single.toJson(), {'source': 'withheld'});
    expect(device.position.listeners, 0);
  });

  testWidgets('the phone measures only while the app is on the screen', (
    tester,
  ) async {
    await start(tester);
    expect(device.position.listeners, 0);
    await saveSos(tester);
    expect(device.position.listeners, 1);

    change(tester, [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]);
    await tester.pump();
    expect(device.position.listeners, 0);

    change(tester, [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]);
    await tester.pump();
    expect(device.position.listeners, 1);

    // It stops by itself.
    await tester.pump(const Duration(minutes: 2, seconds: 1));
    expect(device.position.listeners, 0);
  });
}
