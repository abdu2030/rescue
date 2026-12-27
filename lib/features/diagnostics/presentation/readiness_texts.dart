import 'package:rescue_device/device_reading.dart';

import '../../../core/formatting/byte_size.dart';
import '../domain/entities/phone_status.dart';

String readinessQuestion(ReadinessTopic topic) => switch (topic) {
  ReadinessTopic.saving => 'Can this phone save an SOS?',
  ReadinessTopic.space => 'Is there enough space?',
  ReadinessTopic.battery => 'Is there enough battery?',
  ReadinessTopic.waiting => 'Is every report passed on?',
  ReadinessTopic.internet => 'Is there internet?',
  ReadinessTopic.microphone => 'Can you record a voice note?',
};

/// The button that leads to the solution of a "no".
String readinessFix(ReadinessTopic topic) => switch (topic) {
  ReadinessTopic.saving => 'Try again',
  ReadinessTopic.space => 'Free up space',
  ReadinessTopic.battery => 'Open battery saver',
  ReadinessTopic.waiting => 'Open my reports',
  ReadinessTopic.internet => 'Open internet settings',
  ReadinessTopic.microphone => 'Open app permissions',
};

String readinessExplanation(ReadinessCheck check, PhoneStatus status) {
  final isReady = check.isReady;
  if (check.topic == ReadinessTopic.waiting && status.mayMissReports) {
    return 'The storage of this phone was damaged, so older reports may be missing. Look at My reports.';
  }
  if (isReady == null) return 'This phone does not say.';
  final device = status.device;
  return switch (check.topic) {
    ReadinessTopic.saving =>
      isReady
          ? 'It is stored encrypted on this phone.'
          : 'The protected storage does not open. Call an official emergency number if you need help.',
    ReadinessTopic.space => _space(status, isReady),
    ReadinessTopic.battery => _battery(device, isReady),
    ReadinessTopic.waiting =>
      isReady
          ? 'No report is waiting on this phone.'
          : '${_reports(status.waitingReports)} only on this phone. This version cannot pass reports on yet.',
    ReadinessTopic.internet => switch (device.internet) {
      InternetAccess.working => 'The phone can reach the internet.',
      InternetAccess.unconfirmed =>
        'The phone is on a network that does not reach the internet.',
      _ => 'The phone has no network. You can still save an SOS or a report.',
    },
    ReadinessTopic.microphone =>
      isReady
          ? 'RescueMesh may use the microphone.'
          : 'RescueMesh may not use the microphone. Only voice notes need it.',
  };
}

String _space(PhoneStatus status, bool isReady) {
  final free = '${formatByteSize(status.device.freeBytes!)} free.';
  final stored = status.stored;
  return [
    free,
    if (!isReady) 'Photos and videos may be refused.',
    if (!isReady && (stored?.hasReserve ?? false))
      'Some space is kept for an SOS.',
    if (stored != null && stored.evidenceFiles > 0)
      'RescueMesh keeps ${_files(stored.evidenceFiles)} with ${formatByteSize(stored.evidenceBytes)}.',
  ].join(' ');
}

String _battery(DeviceReading device, bool isReady) {
  final percent = device.batteryPercent;
  final level = percent == null ? '' : '$percent %';
  if (device.isCharging ?? false) {
    return level.isEmpty ? 'Charging.' : '$level, charging.';
  }
  return isReady ? '$level.' : '$level. Battery saver makes it last longer.';
}

String _reports(int count) => count == 1 ? '1 report is' : '$count reports are';

String _files(int count) => count == 1 ? '1 file' : '$count files';
