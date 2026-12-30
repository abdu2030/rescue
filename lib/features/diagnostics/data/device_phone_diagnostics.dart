import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:rescue_device/rescue_device.dart';

import '../../../core/persistence/device_storage.dart';
import '../../../core/persistence/storage_counts.dart';
import '../domain/entities/phone_status.dart';
import '../domain/phone_diagnostics.dart';

class DevicePhoneDiagnostics implements PhoneDiagnostics {
  const DevicePhoneDiagnostics({
    required Future<DeviceStorage> Function() openStorage,
    required String environment,
    RescueDevice device = const RescueDevice(),
    DateTime Function() clock = DateTime.now,
  }) : _openStorage = openStorage,
       _environment = environment,
       _device = device,
       _clock = clock;

  final Future<DeviceStorage> Function() _openStorage;
  final String _environment;
  final RescueDevice _device;
  final DateTime Function() _clock;

  @override
  Future<PhoneStatus> read() async {
    final device = await _device.read();
    final now = _clock();
    StoredStatus? stored;
    String? failure;
    try {
      stored = await _readStored(await _openStorage(), device, now);
    } on Object catch (error) {
      // The message could quote stored text, so only the kind is kept.
      failure = '${error.runtimeType}';
    }
    return PhoneStatus(
      checkedAt: now,
      environment: _environment,
      device: device,
      stored: stored,
      storageFailure: failure,
    );
  }

  @override
  Stream<void> get changes =>
      Stream.fromFuture(_openStorage()).asyncExpand((it) => it.changes);

  Future<StoredStatus> _readStored(
    DeviceStorage storage,
    DeviceReading device,
    DateTime now,
  ) async {
    if ((device.batteryPercent, device.isCharging) case (
      final percent?,
      final isCharging?,
    )) {
      try {
        await storage.battery.record(
          percent: percent,
          isCharging: isCharging,
          now: now,
        );
      } on Object {
        // The phone may be full. An SOS can still be saved, so this is no reason
        // to say that the storage does not work.
      }
    }
    final counts = await readStorageCounts(storage.database, now);
    return StoredStatus(
      schemaVersion: counts.schemaVersion,
      hasReserve: await storage.reserve.isFilled,
      waitingReports: counts.waitingReports,
      unfinishedDrafts: counts.unfinishedDrafts,
      messages: counts.messages,
      refusedReceipts: counts.refusedReceipts,
      refusedSessions: counts.refusedSessions,
      carriedReports: counts.carriedReports,
      cancelledReports: counts.cancelledReports,
      carriedFiles: counts.carriedFiles,
      carriedBytes: counts.carriedBytes,
      arrivedAgain: counts.arrivedAgain,
      refusedMessages: counts.refusedMessages,
      evidenceFiles: counts.evidenceFiles,
      evidenceBytes: counts.evidenceBytes,
      batteryUse: await storage.battery.use(),
      damagedAt: storage.putAsideAt,
    );
  }

  @override
  Future<bool> openSettings(SettingsPage page) => _device.openSettings(page);

  @override
  Future<bool> share(String text) => _device.shareText(text);

  @override
  Future<bool> saveFile(String text) async {
    final saved = await FilePicker.saveFile(
      fileName: 'rescuemesh-diagnostics.txt',
      bytes: utf8.encode(text),
      mimeType: 'text/plain',
    );
    return saved != null;
  }
}
