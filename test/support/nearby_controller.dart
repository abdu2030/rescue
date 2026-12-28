import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/features/mesh_status/mesh_status.dart';
import 'package:rescue_mesh_transport/mesh_transport.dart';

import 'fake_mesh_transport.dart';

const testNotice = BackgroundNotice(channel: 'c', title: 't', text: 'x');

/// The search of an app that is on the screen. Ends with the test.
NearbyPhonesController lookNearby(
  FakeMeshTransport radio, {
  bool? isOn = true,
  SearchProfile profile = SearchProfile.normal,
  DateTime Function() clock = DateTime.now,
}) {
  final nearby = NearbyPhonesController(
    transport: radio,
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
