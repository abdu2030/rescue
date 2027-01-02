import 'dart:async';

import 'package:rescue_device/rescue_device.dart';

import 'fake_phone_diagnostics.dart';
import 'fake_positions.dart';

/// Android, as the test wants it.
class FakeRescueDevice extends RescueDevice {
  DeviceReading reading = readyDevice;

  /// Every plan, null when nothing has to be done.
  final plans = <PlannedWork?>[];
  final _internet = StreamController<void>.broadcast();

  /// What the app does when Android starts it.
  late Future<PlannedWork?> Function(int failures) work;
  late void Function() stopWork;
  late bool hasScreen;

  void changeInternet(InternetAccess internet, {bool isMetered = false}) {
    reading = DeviceReading(internet: internet, isMetered: isMetered);
    _internet.add(null);
  }

  @override
  Future<DeviceReading> read() async => reading;

  /// Where the phone is.
  final position = FakePositionReader(access: PositionAccess.missing);

  @override
  Future<PositionAccess> positionAccess() => position.positionAccess();

  @override
  Future<PositionAccess> askForPosition() => position.askForPosition();

  @override
  Future<List<MeasuredPosition>> lastPositions() => position.lastPositions();

  @override
  Stream<MeasuredPosition> get positions => position.positions;

  @override
  Stream<void> get internetChanges => _internet.stream;

  /// What the compass says. Null for a phone without one.
  Stream<Heading>? headings;

  /// Every text that went to the list of apps.
  final shared = <String>[];

  /// Links from other apps.
  final links = StreamController<String>.broadcast();

  @override
  Stream<Heading> headingAt({
    required double latitude,
    required double longitude,
  }) => headings ?? const Stream.empty();

  @override
  Stream<String> get placeLinks => links.stream;

  @override
  Future<bool> shareText(String text) async {
    shared.add(text);
    return true;
  }

  @override
  Future<void> planWork(PlannedWork? plan) async => plans.add(plan);

  @override
  Future<void> takeWork(
    Future<PlannedWork?> Function(int failures) work, {
    required void Function() onStop,
    required bool hasScreen,
  }) async {
    this.work = work;
    stopWork = onStop;
    this.hasScreen = hasScreen;
  }
}
