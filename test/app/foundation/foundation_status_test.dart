import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/app/foundation/foundation_status.dart';
import 'package:rescue/app/foundation/foundation_status_bar.dart';
import 'package:rescue/app/localization/rescue_localizations.dart';

void main() {
  test('controller starts with truthful offline queued state', () {
    final controller = FoundationStatusController(
      clock: () => DateTime.utc(2026, 8, 6, 9),
    );
    addTearDown(controller.dispose);

    expect(controller.snapshot.internet, InternetReachability.offline);
    expect(controller.snapshot.mesh, MeshReachability.searching);
    expect(controller.snapshot.sync, SyncActivity.queued);
    expect(controller.snapshot.queuedOutboundCount, 0);
    expect(controller.hasAnyRoute, isFalse);
  });

  test('controller reports a route when internet or mesh is connected', () {
    final controller = FoundationStatusController(
      clock: () => DateTime.utc(2026, 8, 6, 9),
    );
    addTearDown(controller.dispose);

    controller.update(mesh: MeshReachability.connected);

    expect(controller.hasAnyRoute, isTrue);
    expect(controller.snapshot.lastUpdatedAt, DateTime.utc(2026, 8, 6, 9));
  });

  testWidgets('status bar exposes internet mesh and sync states', (
    tester,
  ) async {
    final controller = FoundationStatusController(
      initialSnapshot: FoundationStatusSnapshot(
        internet: InternetReachability.limited,
        mesh: MeshReachability.connected,
        sync: SyncActivity.running,
        queuedOutboundCount: 2,
        lastUpdatedAt: DateTime.utc(2026, 8, 6, 9),
      ),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        supportedLocales: RescueLocalizations.supportedLocales,
        localizationsDelegates: const [
          RescueLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(body: FoundationStatusBar(controller: controller)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Internet limited'), findsOneWidget);
    expect(find.text('Mesh connected'), findsOneWidget);
    expect(find.text('Sync running'), findsOneWidget);
    expect(find.text('2 queued'), findsOneWidget);
  });
}
