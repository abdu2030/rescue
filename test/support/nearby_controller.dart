import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/security/session_proof.dart';
import 'package:rescue/features/mesh_status/mesh_status.dart';
import 'package:rescue_device/device_reading.dart';
import 'package:rescue_mesh_transport/mesh_transport.dart';

import 'fake_known_phones.dart';
import 'fake_mesh_transport.dart';
import 'fake_message_stock.dart';
import 'fake_phone_diagnostics.dart';
import 'fake_secure_sessions.dart';
import 'memory_device_identities.dart';

const testNotice = BackgroundNotice(channel: 'c', title: 't', text: 'x');

/// The search of an app that is on the screen. Ends with the test.
NearbyPhonesController lookNearby(
  FakeMeshTransport radio, {
  bool? isOn = true,
  SearchProfile profile = SearchProfile.normal,
  DateTime Function() clock = DateTime.now,
  FakeKnownPhones? known,
  FakeMessageStock? stock,
  Random? random,
  Future<DeviceReading> Function()? readDevice,
}) {
  final nearby = NearbyPhonesController(
    transport: radio,
    sessions: FakeSecureSessions('own'),
    prover: SessionProver(MemoryDeviceIdentities()),
    openKnownPhones: () async => known ??= FakeKnownPhones(),
    openStock: () async => stock ??= FakeMessageStock(),
    readDevice: readDevice ?? () async => readyDevice,
    random: random,
    network: 'test',
    notice: () => testNotice,
    profile: profile,
    clock: clock,
  );
  addTearDown(nearby.dispose);
  return nearby
    ..turn(isOn: isOn)
    ..showApp(isVisible: true);
}
