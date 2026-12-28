import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/features/mesh_status/mesh_status.dart';
import 'package:rescue_mesh_transport/mesh_transport.dart';

import '../../support/fake_mesh_transport.dart';
import '../../support/nearby_controller.dart';

/// Timers need the pretended time of a widget test.
void main() {
  late FakeMeshTransport radio;
  late NearbyPhonesController nearby;

  Future<void> begin(
    WidgetTester tester, {
    TransportState state = TransportState.ready,
    SearchProfile profile = SearchProfile.normal,
    int? problem,
    bool? isOn = true,
  }) async {
    radio = FakeMeshTransport(state: state, problem: problem);
    nearby = lookNearby(radio, isOn: isOn, profile: profile);
    await tester.pump();
  }

  testWidgets('waits until it knows what the person chose', (tester) async {
    await begin(tester, isOn: null);
    expect(radio.searches, isEmpty);
    nearby.turn(isOn: false);
    await tester.pump();
    expect(radio.searches, isEmpty);
    expect(nearby.connected, isNull);
    nearby.turn(isOn: true);
    await tester.pump();
    expect(radio.isSearching, isTrue);
    expect(nearby.connected, 0);
  });

  testWidgets('saves battery, except in an exercise', (tester) async {
    await begin(tester);
    expect(radio.searches.single.isLowPower, isTrue);
    expect(radio.searches.single.network, 'test');
    await begin(tester, profile: SearchProfile.exercise);
    expect(radio.searches.single.isLowPower, isFalse);
  });

  testWidgets('has the same random name for 15 minutes', (tester) async {
    var time = DateTime.utc(2026, 8, 7, 12);
    radio = FakeMeshTransport(state: TransportState.ready);
    nearby = lookNearby(radio, clock: () => time);
    await tester.pump();
    for (final minutes in [14, 1]) {
      nearby.showApp(isVisible: false);
      await tester.pump();
      time = time.add(Duration(minutes: minutes));
      nearby.showApp(isVisible: true);
      await tester.pump();
    }
    final names = [for (final search in radio.searches) search.name];
    expect(names, hasLength(3));
    expect(names[1], names[0]);
    expect(names[2], isNot(names[0]));
    expect(names, everyElement(matches(RegExp(r'^[0-9a-f]{16}$'))));
  });

  testWidgets('stops when nobody looks at the app', (tester) async {
    await begin(tester);
    nearby.showApp(isVisible: false);
    await tester.pump();
    expect(radio.isSearching, isFalse);
    expect(radio.notice, isNull);
    expect(nearby.connected, isNull);
  });

  testWidgets('goes on during an SOS, and says so', (tester) async {
    await begin(tester);
    nearby.hurry(isUrgent: true);
    await tester.pump();
    expect(radio.searches.last.isLowPower, isFalse);
    expect(radio.notice, testNotice);
    nearby.showApp(isVisible: false);
    await tester.pump();
    expect(radio.isSearching, isTrue);
    expect(radio.searches, hasLength(2), reason: 'it was not interrupted');

    // The SOS ended while the screen was off.
    nearby.hurry(isUrgent: false);
    await tester.pump();
    expect(radio.isSearching, isFalse);
    expect(radio.notice, isNull);
  });

  testWidgets('an SOS does not turn on what the person turned off', (
    tester,
  ) async {
    await begin(tester, isOn: false);
    nearby.hurry(isUrgent: true);
    await tester.pump();
    expect(radio.searches, isEmpty);
    expect(radio.notice, isNull);
  });

  testWidgets('tries again when Android refused the background', (
    tester,
  ) async {
    await begin(tester);
    radio.canWorkInBackground = false;
    nearby.hurry(isUrgent: true);
    await tester.pump();
    expect(radio.notice, isNull);
    radio.canWorkInBackground = true;
    nearby.showApp(isVisible: true);
    await tester.pump();
    expect(radio.notice, testNotice);
  });

  testWidgets('comes back by itself after Bluetooth was off', (tester) async {
    await begin(tester);
    nearby.hurry(isUrgent: true);
    await tester.pump();
    radio.change(TransportState.bluetoothOff);
    await tester.pump();
    expect(radio.isSearching, isFalse);
    expect(nearby.connected, isNull);
    // Android would not allow the app to begin this again with the screen off.
    expect(radio.notice, testNotice);
    radio.change(TransportState.ready);
    await tester.pump();
    expect(radio.isSearching, isTrue);
  });

  testWidgets('begins again when Bluetooth was off for only a moment', (
    tester,
  ) async {
    await begin(tester);
    radio
      ..change(TransportState.bluetoothOff)
      ..change(TransportState.ready);
    await tester.pump();
    expect(radio.isSearching, isTrue);
    expect(radio.searches, hasLength(2));
  });

  testWidgets('comes back after the permission was given in the settings', (
    tester,
  ) async {
    await begin(tester, state: TransportState.needsPermission);
    radio.afterPermission = TransportState.permissionBlocked;
    await nearby.askPermission();
    // Without a question, Android only knows that it is not allowed.
    radio.state = TransportState.needsPermission;
    await nearby.refresh();
    expect(nearby.reading!.state, TransportState.permissionBlocked);
    expect(radio.searches, isEmpty);
    radio.state = TransportState.ready;
    await nearby.refresh();
    expect(radio.isSearching, isTrue);
  });

  testWidgets('tries again after a problem, but less and less often', (
    tester,
  ) async {
    await begin(tester, problem: 8007);
    expect(nearby.problem, 8007);
    expect(nearby.connected, isNull);
    for (final (index, seconds) in [15, 30, 60, 120, 240, 300, 300].indexed) {
      await tester.pump(Duration(seconds: seconds - 1));
      expect(radio.searches, hasLength(index + 1));
      await tester.pump(const Duration(seconds: 1));
      expect(radio.searches, hasLength(index + 2));
    }
    radio.problem = null;
    await tester.pump(const Duration(minutes: 5));
    expect(nearby.problem, isNull);
    expect(nearby.connected, 0);
  });

  testWidgets('stops at once in the middle of a start', (tester) async {
    await begin(tester, isOn: false);
    radio.starting = Completer();
    nearby.turn(isOn: true);
    await tester.pump();
    expect(radio.isSearching, isTrue);
    nearby.turn(isOn: false);
    await tester.pump();
    expect(radio.isSearching, isFalse);
    expect(nearby.problem, isNull);
    await tester.pump(const Duration(minutes: 5));
    expect(radio.searches, hasLength(1));
  });

  testWidgets('counts phones only while it is connected', (tester) async {
    await begin(tester);
    var changes = 0;
    nearby.addListener(() => changes++);
    radio.tell(const PeerFound('a', name: 'a'));
    expect(nearby.connected, 0);
    expect(nearby.waiting, 1);
    radio
      ..tell(const PeerAsks('a', name: 'a'))
      ..tell(const PeerConnected('a'));
    expect(nearby.connected, 1);
    expect(nearby.waiting, 0);
    expect(changes, 3);
    radio.tell(const PeerLeft('a'));
    expect(nearby.connected, 0);

    radio
      ..tell(const PeerAsks('b', name: 'b'))
      ..tell(const PeerConnected('b'));
    nearby.turn(isOn: false);
    await tester.pump();
    expect(nearby.connected, isNull);
  });
}
