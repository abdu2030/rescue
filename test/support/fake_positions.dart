import 'dart:async';

import 'package:rescue/core/position/map_point.dart';
import 'package:rescue/core/position/position.dart';
import 'package:rescue/core/protocol/incident_payload.dart';
import 'package:rescue/features/position/position.dart';
import 'package:rescue_device/device_reading.dart';

/// What Android says about where the phone is, as the test wants it.
class FakePositionReader implements PositionReader {
  FakePositionReader({
    this.access = PositionAccess.ready,
    this.last = const [],
  });

  PositionAccess access;

  /// What the person answers when Android asks. Null when nothing may ask.
  PositionAccess? answer;
  List<MeasuredPosition> last;
  int questions = 0;

  /// How many measure at this moment.
  int listeners = 0;
  StreamController<MeasuredPosition>? _measuring;

  void find(MeasuredPosition position) => _measuring!.add(position);

  void fail() => _measuring!.addError(StateError('no satellites'));

  void end() => unawaited(_measuring!.close());

  @override
  Future<PositionAccess> positionAccess() async => access;

  @override
  Future<PositionAccess> askForPosition() async {
    questions++;
    return access = answer ?? (throw StateError('It must not ask.'));
  }

  @override
  Future<List<MeasuredPosition>> lastPositions() async => last;

  @override
  Stream<MeasuredPosition> get positions {
    late final StreamController<MeasuredPosition> controller;
    controller = StreamController(
      onListen: () => listeners++,
      onCancel: () => listeners--,
      sync: true,
    );
    return (_measuring = controller).stream;
  }
}

/// Somewhere in Addis Ababa.
MeasuredPosition measured({
  double latitude = 9.0123456,
  double longitude = 38.7612345,
  double accuracy = 18,
  Duration age = Duration.zero,
  bool isSatellite = true,
}) => (
  latitude: latitude,
  longitude: longitude,
  accuracyMeters: accuracy,
  age: age,
  isSatellite: isSatellite,
);

/// [pin] is what the person chooses on the map.
PositionTools positionTools(
  PositionReader reader, {
  Position? pin,
  List<SettingsPage>? opened,
  DateTime Function() clock = DateTime.now,
}) => PositionTools(
  finder: PositionFinder(reader, clock: clock),
  choosePin: (_) async => pin,
  openSettings: (page) async {
    opened?.add(page);
    return true;
  },
);

/// For pages on which the position does not matter.
PositionTools get noPosition =>
    positionTools(FakePositionReader(access: PositionAccess.missing));

/// A pin that somebody chose at noon.
Position pinAt(MapPoint point, {int accuracyMeters = 20, DateTime? at}) =>
    Position(
      point,
      accuracyMeters: accuracyMeters,
      capturedAt: at ?? DateTime(2026, 8, 5, 12),
    );

Future<ReportedPlace> unknownPlace() async => const ReportedPlace();

final addis = MapPoint(9.0123456, 38.7612345);
