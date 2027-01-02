import 'dart:async';

import 'package:rescue/features/diagnostics/diagnostics.dart';
import 'package:rescue/features/server_upload/server_upload.dart';
import 'package:rescue_device/device_reading.dart';
import 'package:rescue_mesh_transport/mesh_transport.dart';

/// A phone on which every answer is yes.
const readyDevice = DeviceReading(
  freeBytes: 12 * 1024 * 1024 * 1024,
  batteryPercent: 84,
  isCharging: false,
  internet: InternetAccess.working,
  canRecordSound: true,
  position: PositionAccess.ready,
  appVersion: '1.0.0',
  systemVersion: 'Android 14',
  model: 'SM-E135F',
);

const emptyStorage = StoredStatus(
  schemaVersion: 6,
  hasReserve: true,
  waitingReports: 0,
  unfinishedDrafts: 0,
  messages: {},
  refusedReceipts: 0,
  evidenceFiles: 0,
  evidenceBytes: 0,
);

PhoneStatus phoneStatus({
  DeviceReading device = readyDevice,
  StoredStatus? stored = emptyStorage,
  DateTime? checkedAt,
}) => PhoneStatus(
  checkedAt: checkedAt ?? DateTime.utc(2026, 8, 7, 12, 30),
  environment: 'development',
  device: device,
  stored: stored,
);

class FakePhoneDiagnostics implements PhoneDiagnostics {
  FakePhoneDiagnostics([PhoneStatus? status])
    : status = status ?? phoneStatus();

  PhoneStatus status;
  int reads = 0;
  bool canOpenSettings = true;
  final opened = <SettingsPage>[];
  final shared = <String>[];
  final _changes = StreamController<void>.broadcast();

  void announce() => _changes.add(null);

  @override
  Stream<void> get changes => _changes.stream;

  @override
  Future<PhoneStatus> read() async {
    reads++;
    return status;
  }

  @override
  Future<bool> openSettings(SettingsPage page) async {
    opened.add(page);
    return canOpenSettings;
  }

  @override
  Future<bool> share(String text) async {
    shared.add(text);
    return true;
  }

  @override
  Future<bool> saveFile(String text) async => true;
}

/// A phone that is connected to two others.
ServerStatus serverStatus({
  DateTime? answeredAt,
  ServerProblem? problem,
  DateTime? nextTryAt,
}) => (answeredAt: answeredAt, problem: problem, nextTryAt: nextTryAt);

NearbyStatus nearbyStatus({
  TransportState? state = TransportState.ready,
  bool isOn = true,
  int? connected = 2,
  int? problem,
}) => (state: state, isOn: isOn, connected: connected, problem: problem);
