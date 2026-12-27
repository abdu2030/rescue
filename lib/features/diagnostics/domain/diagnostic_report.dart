import '../../../core/formatting/byte_size.dart';
import 'entities/phone_status.dart';

/// The text that a person may share when something does not work.
///
/// It is built only from the numbers and fixed words in [PhoneStatus]. Nothing
/// that somebody wrote, no place, id, file name, or key can get in, because
/// [PhoneStatus] has no field for them.
String diagnosticReport(PhoneStatus status) {
  final device = status.device;
  final stored = status.stored;
  final lines = <String, Object?>{
    'Report format': 1,
    'Created': _minute(status.checkedAt),
    'App': device.appVersion,
    'Environment': status.environment,
    'System': device.systemVersion,
    'Phone model': device.model,
    'Free space': _size(device.freeBytes),
    'Battery': switch (device.batteryPercent) {
      final percent? => '$percent %',
      null => null,
    },
    'Charging': _yesNo(device.isCharging),
    'Internet': device.internet?.name,
    'Microphone allowed': _yesNo(device.canRecordSound),
    'Nearby phones': 'not in this version',
    'Can save reports': _yesNo(status.canSave),
    'Storage problem': ?status.storageFailure,
    if (stored != null) ...{
      'Space kept for an SOS': _yesNo(stored.hasReserve),
      'Database version': stored.schemaVersion,
      'Storage damage found': switch (stored.damagedAt) {
        final damagedAt? => _minute(damagedAt),
        null => 'no',
      },
      'Unfinished reports': stored.unfinishedDrafts,
      'Reports waiting': stored.waitingReports,
      for (final MapEntry(:key, :value) in stored.messages.entries)
        'Messages ${key.name}': value,
      'Refused receipts': stored.refusedReceipts,
      'Evidence files': stored.evidenceFiles,
      'Evidence size': _size(stored.evidenceBytes),
      'Battery use with the app open': switch (stored.batteryUse) {
        (:final percentPerHour, :final measured) =>
          '${percentPerHour.toStringAsFixed(1)} % per hour, '
              'measured for ${measured.inMinutes} minutes',
        null => null,
      },
    },
  };
  return [
    'RescueMesh diagnostics',
    '',
    for (final MapEntry(:key, :value) in lines.entries)
      '$key: ${value ?? 'not known'}',
    '',
  ].join('\n');
}

String _minute(DateTime time) {
  final text = time.toUtc().toIso8601String();
  return '${text.substring(0, 10)} ${text.substring(11, 16)} UTC';
}

String? _size(int? bytes) => bytes == null ? null : formatByteSize(bytes);

String? _yesNo(bool? value) => switch (value) {
  true => 'yes',
  false => 'no',
  null => null,
};
