import 'package:rescue_device/device_reading.dart';

import '../../../../core/device/supply_level.dart';
import '../../../../core/protocol/incident_payload.dart';
import '../../../../core/protocol/receipt_state.dart';

enum ReadinessTopic {
  saving,
  space,
  battery,
  waiting,
  internet,

  /// Whether an SOS can say where the person is.
  position,
  microphone,
}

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

  bool get isSpaceLow => !(_isEnough(spaceLevelOf(device)) ?? true);

  List<ReadinessCheck> get checks => [
    (topic: ReadinessTopic.saving, isReady: canSave),
    (topic: ReadinessTopic.space, isReady: _isEnough(spaceLevelOf(device))),
    (topic: ReadinessTopic.battery, isReady: _isEnough(batteryLevelOf(device))),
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
    (
      topic: ReadinessTopic.position,
      isReady: switch (device.position) {
        final access? => access == PositionAccess.ready,
        null => null,
      },
    ),
    (topic: ReadinessTopic.microphone, isReady: device.canRecordSound),
  ];

  static bool? _isEnough(SupplyLevel? level) =>
      level == null ? null : level == SupplyLevel.enough;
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
    this.carriedReports = 0,
    this.cancelledReports = 0,
    this.carriedFiles = 0,
    this.carriedBytes = 0,
    this.arrivedAgain = 0,
    this.refusedMessages = const {},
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

  /// Locked reports of other people that may still be passed on.
  final int carriedReports;

  /// Of other people. Only their cancellation is still passed on.
  final int cancelledReports;

  /// Photos and recordings of other people, also those that are not complete.
  final int carriedFiles;
  final int carriedBytes;

  /// Messages of others that more than one phone brought.
  final int arrivedAgain;

  /// How often a message of another phone was not stored, for each reason.
  final Map<String, int> refusedMessages;
  final int evidenceFiles;
  final int evidenceBytes;

  /// Battery use of the whole phone while the app was open. Null until it was
  /// measured for long enough.
  final ({double percentPerHour, Duration measured})? batteryUse;

  /// When the storage was found damaged. Older reports may be missing then.
  final DateTime? damagedAt;
}
