import 'package:rescue_device/device_reading.dart';

import '../../../../core/protocol/incident_payload.dart';
import '../../../../core/protocol/receipt_state.dart';

/// Below this, photos and videos may soon be refused.
const lowSpaceBytes = 500 * 1024 * 1024;
const lowBatteryPercent = 20;

enum ReadinessTopic { saving, space, battery, waiting, internet, microphone }

/// The answer to one question. [isReady] is null when the phone does not say.
typedef ReadinessCheck = ({ReadinessTopic topic, bool? isReady});

/// Everything measured about this phone at one moment.
class PhoneStatus {
  const PhoneStatus({
    required this.checkedAt,
    required this.environment,
    required this.device,
    this.stored,
    this.storageFailure,
  });

  final DateTime checkedAt;
  final String environment;
  final DeviceReading device;

  /// Null when the encrypted storage cannot be used, so nothing can be saved.
  final StoredStatus? stored;

  /// The kind of problem with the storage, never its message.
  final String? storageFailure;

  bool get canSave => stored != null;
  int get waitingReports => stored?.waitingReports ?? 0;

  /// True while a report that was lost with damaged storage could still have
  /// been waiting. Later it would have expired anyway.
  bool get mayMissReports => switch (stored?.damagedAt) {
    final damagedAt? => checkedAt.difference(damagedAt) < incidentLifetime,
    null => false,
  };

  bool get isSpaceLow => switch (device.freeBytes) {
    final free? => free < lowSpaceBytes,
    null => false,
  };

  List<ReadinessCheck> get checks => [
    (topic: ReadinessTopic.saving, isReady: canSave),
    (
      topic: ReadinessTopic.space,
      isReady: device.freeBytes == null ? null : !isSpaceLow,
    ),
    (topic: ReadinessTopic.battery, isReady: _isBatteryReady),
    (
      topic: ReadinessTopic.waiting,
      isReady: switch (waitingReports) {
        > 0 => false,
        _ => canSave && !mayMissReports ? true : null,
      },
    ),
    (
      topic: ReadinessTopic.internet,
      isReady: switch (device.internet) {
        final internet? => internet == InternetAccess.working,
        null => null,
      },
    ),
    (topic: ReadinessTopic.microphone, isReady: device.canRecordSound),
  ];

  bool? get _isBatteryReady {
    if (device.isCharging ?? false) return true;
    final percent = device.batteryPercent;
    return percent == null ? null : percent >= lowBatteryPercent;
  }
}

/// What the encrypted storage holds, as numbers only.
class StoredStatus {
  const StoredStatus({
    required this.schemaVersion,
    required this.hasReserve,
    required this.waitingReports,
    required this.unfinishedDrafts,
    required this.messages,
    required this.refusedReceipts,
    this.refusedSessions = const {},
    required this.evidenceFiles,
    required this.evidenceBytes,
    this.batteryUse,
    this.damagedAt,
  });

  final int schemaVersion;

  /// Whether space for an SOS is held back.
  final bool hasReserve;
  final int waitingReports;
  final int unfinishedDrafts;
  final Map<ReceiptState, int> messages;
  final int refusedReceipts;

  /// How often a phone nearby was turned away, for each reason.
  final Map<String, int> refusedSessions;
  final int evidenceFiles;
  final int evidenceBytes;

  /// Battery use of the whole phone while the app was open. Null until it was
  /// measured for long enough.
  final ({double percentPerHour, Duration measured})? batteryUse;

  /// When the storage was found damaged. Older reports may be missing then.
  final DateTime? damagedAt;
}
