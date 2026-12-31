import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/app/app.dart';
import 'package:rescue/app/config/app_environment.dart';
import 'package:rescue/features/server_upload/server_upload.dart';
import 'package:rescue_mesh_transport/mesh_transport.dart';

import '../support/fake_mesh_transport.dart';
import '../support/fake_upload.dart';
import '../support/guest_app.dart';
import '../support/guest_walk.dart';
import '../support/tracking_fakes.dart';

void main() {
  setUpGuest();

  late FakeUploadStock stock;
  late FakeCoordinationServer server;
  late FakeIncidentTracking tracking;
  late FakeMeshTransport radio;
  setUp(() {
    stock = FakeUploadStock();
    server = FakeCoordinationServer();
    tracking = FakeIncidentTracking([]);
    radio = FakeMeshTransport(state: TransportState.ready);
  });

  Future<void> open(WidgetTester tester) async {
    usePhone(tester);
    await tester.pumpWidget(
      RescueMeshApp(
        key: UniqueKey(),
        config: AppEnvironmentConfig(
          environment: AppEnvironment.exercise,
          apiBaseUri: Uri.parse('https://example.invalid'),
        ),
        services: guestServices(
          tracking: tracking,
          transport: radio,
          upload: (server: server, openStock: () async => stock),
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

  testWidgets('reports are handed over while the app is open', (tester) async {
    stock.add('first');
    await open(tester);
    expect(server.asked, [
      ['first'],
    ]);
    await hide(tester);
    stock.add('second');
    await tester.pump(const Duration(minutes: 5));
    expect(server.batches, hasLength(1));
    await show(tester);
    expect(server.asked.last, ['second']);

    await tester.pumpWidget(const SizedBox());
    expect(server.isClosed, isTrue);
  });

  testWidgets('and during an SOS also with the screen off', (tester) async {
    tracking.incidents = [
      trackedSos(updates: [trackedUpdate(savedAt: DateTime.now())]),
    ];
    await open(tester);
    expect(radio.notice!.text, startsWith('Tries the internet'));
    await hide(tester);
    stock.add('first');
    await tester.pump();
    expect(server.batches, hasLength(1));

    tracking
      ..incidents = []
      ..announce();
    await tester.pump();
    await tester.pump();
    stock.add('second');
    await tester.pump(const Duration(minutes: 5));
    expect(server.batches, hasLength(1));
    await show(tester);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a problem with the server can be read', (tester) async {
    server.problem = const ServerException(ServerProblem.noAnswer);
    stock.add('first');
    await open(tester);
    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Is this phone ready?'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.textContaining('It does not answer.'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.textContaining('tries again by itself. Next try'), findsOne);
    await tester.pumpWidget(const SizedBox());
  });
}
