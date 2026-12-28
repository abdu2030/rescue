import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/core/device/supply_level.dart';
import 'package:rescue/core/protocol/phone_capabilities.dart';
import 'package:rescue/features/mesh_status/mesh_status.dart';
import 'package:rescue/l10n/texts.dart';
import 'package:rescue_mesh_transport/mesh_transport.dart';

import '../../support/fake_mesh_transport.dart';
import '../../support/nearby_controller.dart';
import '../../support/nearby_phone.dart';

void main() {
  late int openedPermissions;
  late bool canOpenPermissions;
  late NearbyPhonesController nearby;

  setUp(() {
    openedPermissions = 0;
    canOpenPermissions = true;
  });

  Future<void> open(
    WidgetTester tester,
    FakeMeshTransport transport, {
    bool isOn = true,
  }) async {
    nearby = lookNearby(transport, isOn: isOn);
    tester.view.physicalSize = const Size(400, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        localizationsDelegates: RescueLocalizations.localizationsDelegates,
        home: NearbyPhonesPage(
          controller: nearby,
          onSearch: (isOn) => nearby.turn(isOn: isOn),
          openPermissions: () async {
            openedPermissions++;
            return canOpenPermissions;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  String shown(String code) =>
      '${code.substring(0, 3)}\u00a0${code.substring(3)}';

  Future<void> press(WidgetTester tester, String label) async {
    final button = find.ancestor(
      of: find.text(label),
      matching: find.bySubtype<ButtonStyleButton>(),
    );
    expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  /// The person was in the settings and comes back.
  Future<void> comeBack(WidgetTester tester) async {
    await nearby.refresh();
    await tester.pumpAndSettle();
  }

  testWidgets('explains before Android asks', (tester) async {
    final transport = FakeMeshTransport();
    await open(tester, transport);
    expect(transport.questions, 0);
    expect(find.text('Allow finding phones nearby?'), findsOneWidget);
    expect(find.text('SOS and reports work without it'), findsOneWidget);
    expect(find.text('Reports stay on this phone'), findsOneWidget);
    expect(find.textContaining('but not your reports'), findsOneWidget);
    expect(find.text('Phones close by can notice it'), findsOneWidget);
    expect(find.textContaining('location'), findsNothing);
  });

  testWidgets('leads from the permission to the search', (tester) async {
    final transport = FakeMeshTransport();
    await open(tester, transport);
    await press(tester, 'Continue');
    expect(transport.questions, 1);
    expect(transport.isSearching, isFalse);
    await press(tester, 'Turn on Bluetooth');
    expect(transport.isSearching, isTrue);
    expect(find.text('Looking for phones nearby'), findsOneWidget);
  });

  testWidgets('says what it knows about a connected phone', (tester) async {
    final transport = FakeMeshTransport(state: TransportState.ready);
    await open(tester, transport);
    transport.tell(const PeerFound('a', name: 'a'));
    await tester.pump();
    expect(find.text('Looking for phones nearby'), findsOneWidget);
    expect(find.textContaining('1 more phone was found'), findsOneWidget);
    final other = (await NearbyPhone('a').connectTo(transport))!;
    await tester.pump();
    expect(find.text('1 phone nearby'), findsOneWidget);
    expect(find.textContaining('compare the numbers'), findsOneWidget);
    expect(find.text('Number ${shown(other.code)}'), findsOneWidget);
    expect(find.text('Numbers not compared yet'), findsOneWidget);
    expect(find.textContaining('Independent experts have not'), findsOneWidget);
    expect(find.text('Reports stay on this phone'), findsOneWidget);
    transport.tell(const PeerLeft('a'));
    await tester.pump();
    expect(find.text('Looking for phones nearby'), findsOneWidget);
  });

  testWidgets('two people compare the numbers', (tester) async {
    final transport = FakeMeshTransport(state: TransportState.ready);
    await open(tester, transport);
    final other = (await NearbyPhone('a').connectTo(transport))!;
    await tester.pump();
    await tester.tap(find.text('Numbers not compared yet'));
    await tester.pumpAndSettle();
    expect(find.text(shown(other.code)), findsOneWidget);
    expect(
      find.bySemanticsLabel(other.code.split('').join(' ')),
      findsOneWidget,
    );
    await press(tester, 'The same number is there');
    expect(find.text('You know this phone'), findsOneWidget);
    expect(find.text(shown(other.code)), findsNothing);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Phones you compared'), findsOneWidget);
    // Connected now, and in the list of all known phones.
    expect(find.text('You compared the numbers'), findsNWidgets(2));

    transport.tell(const PeerLeft('a'));
    await tester.pump();
    await tester.tap(find.text('You compared the numbers'));
    await tester.pumpAndSettle();
    await press(tester, 'Forget this phone');
    expect(find.text('This phone is not connected'), findsOneWidget);
  });

  testWidgets('says when a phone nearby would be a bad carrier', (
    tester,
  ) async {
    final transport = FakeMeshTransport(state: TransportState.ready);
    await open(tester, transport);
    await NearbyPhone('a').connectTo(transport);
    await tester.pump();
    expect(find.textContaining('battery is'), findsNothing);
    expect(find.text('Its storage is almost full'), findsNothing);
    transport.tell(const PeerLeft('a'));

    await NearbyPhone(
      'b',
      capabilities: const PhoneCapabilities.ofThisVersion(
        battery: SupplyLevel.critical,
        space: SupplyLevel.low,
      ),
    ).connectTo(transport);
    await tester.pump();
    expect(find.text('Its battery is almost empty'), findsOneWidget);
    expect(find.text('Its storage is almost full'), findsOneWidget);

    await tester.tap(find.text('Numbers not compared yet'));
    await tester.pumpAndSettle();
    expect(find.text('What the other phone says'), findsOneWidget);
    expect(find.text('Almost none'), findsOneWidget);
    expect(find.text('Low'), findsOneWidget);
    transport.tell(const PeerLeft('b'));
    await tester.pumpAndSettle();
    expect(find.text('What the other phone says'), findsNothing);
  });

  testWidgets('a phone with another number is turned away', (tester) async {
    final transport = FakeMeshTransport(state: TransportState.ready);
    await open(tester, transport);
    final other = NearbyPhone('a');
    await other.connectTo(transport);
    await tester.pump();
    await tester.tap(find.text('Numbers not compared yet'));
    await tester.pumpAndSettle();
    await press(tester, 'The number is not there');
    expect(find.text('This phone is turned away'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Looking for phones nearby'), findsOneWidget);
    await other.connectTo(transport);
    await tester.pumpAndSettle();
    expect(find.text('A phone was turned away'), findsOneWidget);
    expect(find.textContaining('turned it away before'), findsOneWidget);
  });

  testWidgets('says when the phone left during the comparison', (tester) async {
    final transport = FakeMeshTransport(state: TransportState.ready);
    await open(tester, transport);
    await NearbyPhone('a').connectTo(transport);
    await tester.pump();
    await tester.tap(find.text('Numbers not compared yet'));
    await tester.pumpAndSettle();
    transport.tell(const PeerLeft('a'));
    await tester.pumpAndSettle();
    expect(find.text('This phone is not connected'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
  });

  testWidgets('the person can turn it off and on', (tester) async {
    final transport = FakeMeshTransport(state: TransportState.ready);
    await open(tester, transport);
    await press(tester, 'Turn the search off');
    expect(transport.isSearching, isFalse);
    expect(find.text('The search is off'), findsOneWidget);
    // Bluetooth does not matter then.
    transport.change(TransportState.bluetoothOff);
    await tester.pumpAndSettle();
    expect(find.text('The search is off'), findsOneWidget);
    transport.change(TransportState.ready);
    await press(tester, 'Turn the search on');
    expect(transport.isSearching, isTrue);
  });

  testWidgets('says what older phones call the permission', (tester) async {
    await open(tester, FakeMeshTransport(asksForLocation: true));
    expect(find.text('Android calls it “location”'), findsOneWidget);
    await open(
      tester,
      FakeMeshTransport(state: TransportState.ready, asksForLocation: true),
    );
    expect(find.text('Android calls it “location”'), findsNothing);
  });

  testWidgets('can ask again after the first no', (tester) async {
    final transport = FakeMeshTransport()
      ..afterPermission = TransportState.needsPermission;
    await open(tester, transport);
    await press(tester, 'Continue');
    await press(tester, 'Continue');
    expect(transport.questions, 2);
  });

  testWidgets('leads to the settings when Android does not ask any more', (
    tester,
  ) async {
    final transport = FakeMeshTransport()
      ..afterPermission = TransportState.permissionBlocked;
    await open(tester, transport);
    await press(tester, 'Continue');
    // Without a question, Android only knows that it is not allowed.
    transport.state = TransportState.needsPermission;
    await comeBack(tester);
    expect(find.text('Android does not ask again'), findsOneWidget);
    await press(tester, 'Open app permissions');
    expect(openedPermissions, 1);

    canOpenPermissions = false;
    await press(tester, 'Open app permissions');
    expect(find.textContaining('did not open'), findsOneWidget);

    transport.state = TransportState.ready;
    await comeBack(tester);
    expect(find.text('Looking for phones nearby'), findsOneWidget);
  });

  testWidgets('explains a phone without the parts it needs', (tester) async {
    await open(tester, FakeMeshTransport(state: TransportState.missingService));
    expect(find.text('This phone cannot find phones nearby'), findsOneWidget);
    expect(find.text('SOS and reports work without it'), findsOneWidget);
    expect(find.textContaining('but not your reports'), findsNothing);
    expect(find.byType(FilledButton), findsNothing);
  });

  testWidgets('gives the number of a problem with the radio', (tester) async {
    final transport = FakeMeshTransport(
      state: TransportState.ready,
      problem: 8007,
    );
    await open(tester, transport);
    expect(find.text('The search did not start'), findsOneWidget);
    expect(find.textContaining('Problem number 8007'), findsOneWidget);
    expect(find.textContaining('Location must also be on'), findsNothing);

    transport.asksForLocation = true;
    await comeBack(tester);
    expect(find.textContaining('Location must also be on'), findsOneWidget);
  });

  testWidgets('does not guess', (tester) async {
    await open(tester, FakeMeshTransport(state: null));
    expect(find.text('Not known'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
  });
}
