import 'package:rescue_device/device_reading.dart';

import '../../../core/device/supply_level.dart';
import '../../../core/formatting/byte_size.dart';
import '../../../l10n/report_travel.dart';
import '../../../l10n/texts.dart';
import '../../server_upload/domain/coordination_server.dart';
import '../domain/entities/phone_status.dart';

/// What happened, and what the person can do. Null when all is well.
String? serverProblemText(RescueLocalizations texts, ServerProblem? problem) =>
    switch (problem) {
      ServerProblem.noAnswer => texts.serverSilent,
      ServerProblem.notBelieved => texts.serverNotBelieved,
      ServerProblem.refused => texts.serverRefused,
      ServerProblem.busy || null => null,
    };

String readinessQuestion(RescueLocalizations texts, ReadinessTopic topic) =>
    switch (topic) {
      ReadinessTopic.saving => texts.readinessSaving,
      ReadinessTopic.space => texts.readinessSpace,
      ReadinessTopic.battery => texts.readinessBattery,
      ReadinessTopic.waiting => texts.readinessWaiting,
      ReadinessTopic.internet => texts.readinessInternet,
      ReadinessTopic.position => texts.readinessPosition,
      ReadinessTopic.microphone => texts.readinessMicrophone,
    };

/// The button that leads to the solution of a "no". Null when there is none.
String? readinessFix(
  RescueLocalizations texts,
  ReadinessTopic topic,
  DeviceReading device,
) => switch (topic) {
  ReadinessTopic.saving => texts.tryAgain,
  ReadinessTopic.space => texts.fixSpace,
  ReadinessTopic.battery => texts.fixBattery,
  ReadinessTopic.waiting => texts.fixWaiting,
  ReadinessTopic.internet => texts.fixInternet,
  ReadinessTopic.position => switch (device.position) {
    PositionAccess.missing => null,
    PositionAccess.off => texts.positionOpenSettings,
    PositionAccess.needsPermission => texts.positionAllow,
    _ => texts.openPermissions,
  },
  ReadinessTopic.microphone => texts.openPermissions,
};

String readinessExplanation(
  RescueLocalizations texts,
  ReadinessCheck check,
  PhoneStatus status,
  ReportTravel travel,
) {
  final isReady = check.isReady;
  if (check.topic == ReadinessTopic.waiting && status.mayMissReports) {
    return texts.readinessDamaged;
  }
  if (isReady == null) return texts.readinessNoAnswer;
  final device = status.device;
  return switch (check.topic) {
    ReadinessTopic.saving => isReady ? texts.savingYes : texts.savingNo,
    ReadinessTopic.space => _space(texts, status, isReady),
    ReadinessTopic.battery => _battery(texts, device, isReady, travel),
    ReadinessTopic.waiting =>
      isReady
          ? texts.waitingYes
          : travel.works
          ? texts.travelWaitingNo(status.waitingReports)
          : texts.waitingNo(status.waitingReports),
    ReadinessTopic.internet => switch (device.internet) {
      InternetAccess.working => texts.internetYes,
      InternetAccess.unconfirmed => texts.internetNoAccess,
      _ => texts.internetNo,
    },
    ReadinessTopic.position => switch (device.position!) {
      PositionAccess.ready => texts.positionYes,
      PositionAccess.onlyRoughly => texts.positionOnlyRough,
      PositionAccess.needsPermission => texts.positionNotAllowed,
      PositionAccess.blocked => texts.positionBlocked,
      PositionAccess.off => texts.positionOff,
      PositionAccess.missing => texts.positionMissing,
    },
    ReadinessTopic.microphone =>
      isReady ? texts.microphoneYes : texts.microphoneNo,
  };
}

String _space(RescueLocalizations texts, PhoneStatus status, bool isReady) {
  final stored = status.stored;
  return [
    texts.spaceFree(formatByteSize(status.device.freeBytes!)),
    if (!isReady) texts.spaceRefused,
    if (!isReady && (stored?.hasReserve ?? false)) texts.spaceReserve,
    if (stored != null && stored.evidenceFiles > 0)
      texts.spaceFiles(
        stored.evidenceFiles,
        formatByteSize(stored.evidenceBytes),
      ),
  ].join(' ');
}

String _battery(
  RescueLocalizations texts,
  DeviceReading device,
  bool isReady,
  ReportTravel travel,
) {
  final percent = device.batteryPercent;
  if (percent == null) return texts.batteryCharging;
  if (device.isCharging ?? false) return texts.batteryChargingAt(percent);
  if (isReady) return texts.batteryYes(percent);
  return percent < criticalBatteryPercent && travel.works
      ? texts.batteryCritical(percent)
      : texts.batteryNo(percent);
}
