import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/app/app.dart';
import 'package:rescue/app/config/app_environment.dart';
import 'package:rescue/features/delivery_tracking/delivery_tracking.dart';
import 'package:rescue_mesh_transport/mesh_transport.dart';

import '../support/fake_mesh_transport.dart';
import '../support/guest_app.dart';
import '../support/guest_walk.dart';
import '../support/memory_secure_store.dart';
import '../support/nearby_phone.dart';
import '../support/tracking_fakes.dart';

void main() {
  setUpGuest();

  late FakeMeshTransport radio;
  late FakeIncidentTracking tracking;
  late MemorySecureStore settings;
  setUp(() {
    radio = FakeMeshTransport(state: TransportState.ready);
    tracking = FakeIncidentTracking([]);
    settings = MemorySecureStore();
  });

  Future<void> open(
    WidgetTester tester, {
    AppEnvironment environment = AppEnvironment.production,
  }) async {
    usePhone(tester);
    await tester.pumpWidget(
      RescueMeshApp(
        key: UniqueKey(),
        config: AppEnvironmentConfig(
          environment: environment,
          apiBaseUri: Uri.parse('https://example.invalid'),
        ),
        services: guestServices(
          tracking: tracking,
          transport: radio,
          settingsStore: settings,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> hide(WidgetTester tester) async {
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await tester.pump();
  }

  Future<void> show(WidgetTester tester) async {
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
  }

  TrackedIncident sos({Duration age = Duration.zero}) => trackedSos(
    updates: [trackedUpdate(savedAt: DateTime.now().subtract(age))],
  );

  testWidgets('looks for phones only while the app is open', (tester) async {
    await open(tester);
    expect(radio.isSearching, isTrue);
    expect(radio.searches.single.isLowPower, isTrue);
    expect(find.textContaining('No phones nearby.'), findsOneWidget);
    await hide(tester);
    expect(radio.isSearching, isFalse);
    expect(radio.notice, isNull);
    await show(tester);
    expect(radio.isSearching, isTrue);
  });

  testWidgets('an exercise never meets phones in real use', (tester) async {
    await open(tester);
    await open(tester, environment: AppEnvironment.exercise);
    expect(
      {
        for (final search in radio.searches)
          (search.network, search.isLowPower),
      },
      {('org.rescuemesh.production', true), ('org.rescuemesh.exercise', false)},
    );
  });

  testWidgets('goes on with the screen off until the SOS ends', (tester) async {
    await open(tester);
    tracking
      ..incidents = [sos()]
      ..announce();
    await tester.pumpAndSettle();
    expect(radio.searches.last.isLowPower, isFalse);
    expect(radio.notice!.title, 'Your SOS is active');
    expect(radio.notice!.text, contains('cannot pass the SOS on yet'));
    await hide(tester);
    expect(radio.isSearching, isTrue);

    tracking
      ..incidents = []
      ..announce();
    await tester.pump();
    await tester.pump();
    expect(radio.isSearching, isFalse);
    expect(radio.notice, isNull);
    await show(tester);
  });

  testWidgets('an SOS that is too old does not keep the radio on', (
    tester,
  ) async {
    tracking.incidents = [sos(age: const Duration(hours: 73))];
    await open(tester);
    expect(radio.searches.single.isLowPower, isTrue);
    expect(radio.notice, isNull);
  });

  testWidgets('says how many phones it is connected to', (tester) async {
    await open(tester);
    radio.tell(const PeerFound('a', name: 'a'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No phones nearby.'), findsOneWidget);
    await NearbyPhone('a').connectTo(radio);
    await tester.pumpAndSettle();
    expect(find.textContaining('1 phone nearby.'), findsOneWidget);
    radio.change(TransportState.bluetoothOff);
    await tester.pumpAndSettle();
    expect(find.textContaining('nearby.'), findsNothing);
  });

  testWidgets('stays off after a restart when the person turned it off', (
    tester,
  ) async {
    settings.values['rescuemesh.settings.search'] = 'off';
    tracking.incidents = [sos()];
    await open(tester);
    expect(radio.searches, isEmpty);
    expect(radio.notice, isNull);
    expect(find.textContaining('nearby.'), findsNothing);
  });
}
