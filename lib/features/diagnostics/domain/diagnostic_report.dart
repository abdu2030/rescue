import 'package:rescue_mesh_transport/mesh_transport.dart';

import '../../../core/formatting/byte_size.dart';
import 'entities/nearby_status.dart';
import 'entities/phone_status.dart';
import 'entities/server_status.dart';

/// The text that a person may share when something does not work.
///
/// It is built only from the numbers and fixed words in [PhoneStatus],
/// [NearbyStatus], and [ServerStatus]. Nothing that somebody wrote, no place, id,
/// file name, or key can get in, because they have no field for them. [server] is null when this version knows no server.
String diagnosticReport(
  PhoneStatus status,
  NearbyStatus nearby,
  ServerStatus? server,
) {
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
    // Never a position, only whether the app could find one.
    'Finding the position': device.position?.name,
    'Nearby phones': _nearby(nearby),
    'Server': _server(server),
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
      for (final MapEntry(:key, :value) in stored.refusedSessions.entries)
        'Phones turned away, $key': value,
      'Reports carried for others': stored.carriedReports,
      'Cancelled reports of others': stored.cancelledReports,
      'Files carried for others': stored.carriedFiles,
      'Size of files carried for others': _size(stored.carriedBytes),
      'Messages that came more than once': stored.arrivedAgain,
      for (final MapEntry(:key, :value) in stored.refusedMessages.entries)
        'Messages not taken, $key': value,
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

String? _nearby(NearbyStatus nearby) => switch (nearby) {
  (state: null, isOn: _, connected: _, problem: _) => null,
  (state: _, isOn: false, connected: _, problem: _) => 'switched off',
  (state: TransportState.ready, isOn: _, connected: final count?, problem: _) =>
    'looking for them, connected to $count',
  (state: TransportState.ready, isOn: _, connected: _, problem: final it?) =>
    'problem $it',
  (state: TransportState.ready, isOn: _, connected: _, problem: _) =>
    'starting',
  (:final state?, isOn: _, connected: _, problem: _) => state.name,
};

String _server(ServerStatus? server) {
  if (server == null) return 'no address';
  final answeredAt = server.answeredAt;
  return [
    if (server.problem case final problem?) 'problem ${problem.name}',
    if (answeredAt == null)
      'no answer yet'
    else
      'last answer ${_minute(answeredAt)}',
  ].join(', ');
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
