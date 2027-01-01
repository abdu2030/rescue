import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/device/supply_level.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/protocol/phone_capabilities.dart';
import 'package:rescue/features/mesh_status/domain/message_exchange.dart';
import 'package:rescue/features/mesh_status/mesh_status.dart';
import 'package:rescue_device/device_reading.dart';
import 'package:rescue_mesh_transport/mesh_transport.dart';

import '../../support/fake_known_phones.dart';
import '../../support/fake_mesh_transport.dart';
import '../../support/fake_message_stock.dart';
import '../../support/nearby_controller.dart';
import '../../support/nearby_phone.dart';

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

  testWidgets('gets a new name also during one long search', (tester) async {
    var time = DateTime.utc(2026, 8, 7, 12);
    radio = FakeMeshTransport(state: TransportState.ready);
    nearby = lookNearby(radio, clock: () => time)..hurry(isUrgent: true);
    await tester.pump();
    nearby.showApp(isVisible: false);
    await NearbyPhone('a').connectTo(radio);
    expect(nearby.connected, 1);
    for (var i = 0; i < 4; i++) {
      time = time.add(NearbyPhonesController.nameLifetime);
      await tester.pump(NearbyPhonesController.nameLifetime);
    }
    expect({for (final search in radio.searches) search.name}, hasLength(5));
    // The connections ended with the old name.
    expect(nearby.connected, 0);
    expect(radio.isSearching, isTrue);
  });

  testWidgets('gets a new name after the phone slept or its clock changed', (
    tester,
  ) async {
    for (final change in const [Duration(hours: 1), Duration(hours: -1)]) {
      var time = DateTime.utc(2026, 8, 7, 12);
      radio = FakeMeshTransport(state: TransportState.ready);
      nearby = lookNearby(radio, clock: () => time);
      await tester.pump();
      time = time.add(change);
      radio.tell(const PeerFound('a', name: 'a'));
      await tester.pump();
      expect(radio.searches, hasLength(2));
      expect(radio.searches.last.name, isNot(radio.searches.first.name));
    }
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

  testWidgets('the SOS goes first, and then the radio gets more power', (
    tester,
  ) async {
    await begin(tester);
    radio.tell(const PeerFound('a', name: 'a'));
    await NearbyPhone('a').connectTo(radio);
    await tester.pumpAndSettle();
    expect(nearby.connected, 1);

    nearby.hurry(isUrgent: true);
    await tester.pump(const Duration(seconds: 19));
    expect(radio.notice, testNotice);
    expect(radio.searches, hasLength(1));
    expect(nearby.connected, 1);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(radio.searches, hasLength(2));
    expect(radio.searches.last.isLowPower, isFalse);

    // Its end reaches the phones that are connected, too.
    await NearbyPhone('a').connectTo(radio);
    await tester.pumpAndSettle();
    nearby.hurry(isUrgent: false);
    await tester.pump(const Duration(seconds: 5));
    expect(radio.searches, hasLength(2));

    // Nobody is left to wait for.
    radio.tell(const PeerLeft('a'));
    await tester.pump();
    await tester.pump();
    expect(radio.searches, hasLength(3));
    expect(radio.searches.last.isLowPower, isTrue);
  });

  testWidgets('an SOS in an exercise changes nothing for the radio', (
    tester,
  ) async {
    await begin(tester, profile: SearchProfile.exercise);
    nearby.hurry(isUrgent: true);
    await tester.pump();
    expect(radio.searches, hasLength(1));
    expect(radio.notice, testNotice);
    nearby.showApp(isVisible: false);
    await tester.pump();
    expect(radio.isSearching, isTrue);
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
    radio.tell(const PeerFound('a', name: 'a'));
    expect(nearby.connected, 0);
    expect(nearby.waiting, 1);
    var changes = 0;
    nearby.addListener(() => changes++);
    final other = (await NearbyPhone('a').connectTo(radio))!;
    expect(nearby.connected, 1);
    expect(nearby.phones.single.code, other.code);
    expect(nearby.waiting, 0);
    expect(changes, greaterThan(0));
    radio.tell(const PeerLeft('a'));
    expect(nearby.connected, 0);

    await NearbyPhone('b').connectTo(radio);
    nearby.turn(isOn: false);
    await tester.pump();
    expect(nearby.connected, isNull);
    expect(nearby.phones, isEmpty);
  });

  testWidgets('says roughly how much battery and space it has', (tester) async {
    Future<PhoneCapabilities> hear(DeviceReading device) async {
      radio = FakeMeshTransport(state: TransportState.ready);
      nearby = lookNearby(radio, readDevice: () async => device);
      await tester.pump();
      return (await NearbyPhone('a').connectTo(radio))!.capabilities;
    }

    final tired = await hear(
      const DeviceReading(batteryPercent: 7, freeBytes: 300 * 1024 * 1024),
    );
    expect(tired.battery, SupplyLevel.critical);
    expect(tired.space, SupplyLevel.low);
    expect(utf8.decode(tired.encode()), isNot(contains('7')));
    expect((await hear(const DeviceReading())).battery, isNull);
  });

  testWidgets('does not wait for a phone that does not measure', (
    tester,
  ) async {
    radio = FakeMeshTransport(state: TransportState.ready);
    nearby = lookNearby(
      radio,
      readDevice: () => Completer<DeviceReading>().future,
    );
    await tester.pump();
    final other = NearbyPhone('a').connectTo(radio);
    await tester.pump();
    expect(nearby.connected, 0);
    await tester.pump(const Duration(seconds: 1));
    expect((await other)!.capabilities.battery, isNull);
    expect(nearby.connected, 1);
  });

  testWidgets('swaps messages with a phone nearby', (tester) async {
    const kinds = {PayloadType.sosCreated};
    final stock = FakeMessageStock([stockItem('own'), stockItem('both')])
      ..kinds = kinds;
    radio = FakeMeshTransport(state: TransportState.ready);
    nearby = lookNearby(radio, stock: stock);
    await tester.pump();
    final phone = await NearbyPhone(
      'a',
      capabilities: const PhoneCapabilities.ofThisVersion(takes: kinds),
    ).connectTo(radio);
    expect(phone!.capabilities.takes, kinds);
    final others = FakeMessageStock([stockItem('both'), stockItem('other')]);
    final other = MessageExchange(
      phone,
      fingerprint: await phone.talk.fingerprint,
      openStock: () async => others,
      clock: DateTime.now,
    )..update(others.items);
    other.listen().ignore();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(stock.taken, ['other']);
    expect(others.taken, ['own']);
    expect(stock.proven, ['own > receipt own']);
    expect(nearby.connected, 1);

    // Nonsense ends the connection, and the page can say why.
    await phone.talk.tell(utf8.encode('nonsense'));
    await tester.pump();
    expect(nearby.connected, 0);
    expect(nearby.lastRefusal, Refusal.otherVersion);
  });

  group('known phones:', () {
    late FakeKnownPhones known;
    final phone = NearbyPhone('a');

    Future<void> beginKnowing(WidgetTester tester, [PhoneTrust? trust]) async {
      known = FakeKnownPhones({await phone.deviceId: ?trust});
      radio = FakeMeshTransport(state: TransportState.ready);
      nearby = lookNearby(radio, known: known);
      await tester.pump();
    }

    testWidgets('recognises a phone that was compared', (tester) async {
      await beginKnowing(tester);
      await phone.connectTo(radio);
      expect(known.seen, isEmpty);
      final deviceId = await phone.deviceId;
      expect(nearby.knownPhone(deviceId), isNull);
      expect(await nearby.compare(nearby.phones.single, isSame: true), isTrue);
      expect(nearby.knownPhone(deviceId)!.trust, PhoneTrust.compared);
      expect(nearby.connected, 1);

      radio.tell(const PeerLeft('a'));
      await phone.connectTo(radio);
      expect(known.seen, [deviceId]);

      expect(await nearby.forget(deviceId), isTrue);
      expect(nearby.known, isEmpty);
      expect(nearby.connected, 1, reason: 'a stranger may be connected too');
    });

    testWidgets('turns a phone away after the numbers were different', (
      tester,
    ) async {
      await beginKnowing(tester);
      await phone.connectTo(radio);
      await nearby.compare(nearby.phones.single, isSame: false);
      expect(nearby.connected, 0);
      expect(known.trust.values, [PhoneTrust.blocked]);

      expect(await phone.connectTo(radio), isNull);
      expect(nearby.connected, 0);
      expect(nearby.lastRefusal, Refusal.blocked);
      expect(known.refusals, [Refusal.blocked]);

      // The person changed their mind.
      await nearby.forget(await phone.deviceId);
      await phone.connectTo(radio);
      expect(nearby.connected, 1);
      expect(nearby.lastRefusal, isNull);
    });

    testWidgets('a phone that an organisation blocked may still bring an SOS', (
      tester,
    ) async {
      await beginKnowing(tester, PhoneTrust.compared);
      final deviceId = await phone.deviceId;
      expect(nearby.isWithdrawn(deviceId), isFalse);
      known.withdrawn.add(deviceId);
      await nearby.reloadKnown();
      expect(nearby.isWithdrawn(deviceId), isTrue);
      await phone.connectTo(radio);
      expect(nearby.connected, 1);
      expect(known.refusals, isEmpty);
    });

    testWidgets('a phone that this person turned away stays away', (
      tester,
    ) async {
      await beginKnowing(tester, PhoneTrust.blocked);
      known.withdrawn.add(await phone.deviceId);
      await nearby.reloadKnown();
      expect(await phone.connectTo(radio), isNull);
      expect(known.refusals, [Refusal.blocked]);
    });

    testWidgets('says when an answer was not kept', (tester) async {
      await beginKnowing(tester);
      await phone.connectTo(radio);
      known.isBroken = true;
      expect(await nearby.compare(nearby.phones.single, isSame: true), isFalse);
      expect(nearby.known, isEmpty);
      // It is turned away also then.
      expect(
        await nearby.compare(nearby.phones.single, isSame: false),
        isFalse,
      );
      expect(nearby.connected, 0);
    });
  });
}
