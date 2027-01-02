import 'package:rescue_device/device_reading.dart';

import '../../../core/persistence/incident_outbox.dart';
import '../../../core/protocol/incident_payload.dart';
import '../../../core/protocol/message_envelope.dart';
import '../domain/entities/saved_incident.dart';
import '../domain/entities/sos_answer.dart';
import '../domain/incident_reporting_services.dart';
import 'incident_payloads.dart';

/// Stores an SOS in the encrypted database before anything else happens.
class EncryptedSosOutbox implements SosOutbox {
  const EncryptedSosOutbox(
    this._outbox, {
    required Future<DeviceReading> Function() readDevice,
    DateTime Function() clock = DateTime.now,
  }) : _readDevice = readDevice,
       _clock = clock;

  final IncidentOutbox _outbox;
  final Future<DeviceReading> Function() _readDevice;
  final DateTime Function() _clock;

  @override
  Future<SavedIncident> save({
    required String languageCode,
    required Future<ReportedPlace> Function() findPlace,
  }) async {
    // First of all, so that closing the app from here on cannot lose it.
    final stored = await _outbox.storeUnsigned(
      payloadType: PayloadType.sosCreated,
      priority: MessagePriority.critical,
      details: sosDetails(capturedAt: _clock(), languageCode: languageCode),
      holdFor: sosCancelWindow,
    );
    final (device, place) = await (
      _soon(_readDevice, orElse: const DeviceReading()),
      _soon(findPlace, orElse: const ReportedPlace()),
    ).wait;
    final queued = await _outbox.queueStored(
      stored,
      moreDetails: {
        'batteryPercent': ?device.batteryPercent,
        'location': place.toJson(),
      },
    );
    return savedIncident(
      queued,
      isExercise: _outbox.isExercise,
      batteryPercent: device.batteryPercent,
      place: place,
    );
  }

  /// An SOS never waits long for something that is good to know.
  static Future<T> _soon<T>(
    Future<T> Function() read, {
    required T orElse,
  }) async {
    try {
      return await read().timeout(const Duration(milliseconds: 300));
    } on Object {
      return orElse;
    }
  }

  @override
  Future<void> add(String incidentId, SosAnswer answer) =>
      _outbox.correct(incidentId, changes: answerChanges(answer));

  @override
  Future<void> end(String incidentId) =>
      _outbox.cancel(incidentId, reason: CancellationReason.noLongerNeeded);

  @override
  Future<SosCancellation> cancel(String incidentId) async {
    if (await _outbox.withdraw(incidentId)) return SosCancellation.removed;
    await _outbox.cancel(incidentId, reason: CancellationReason.mistake);
    return SosCancellation.signed;
  }

  @override
  Future<bool> passOnNow(String incidentId) => _outbox.release(incidentId);
}

SavedIncident savedIncident(
  QueuedIncident queued, {
  required bool isExercise,
  int? batteryPercent,
  ReportedPlace place = const ReportedPlace(),
}) => SavedIncident(
  incidentId: queued.incidentId,
  waitsFor: queued.waitsFor,
  isExercise: isExercise,
  batteryPercent: batteryPercent,
  place: place,
);
