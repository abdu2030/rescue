import 'dart:async';
import 'dart:math';

import 'package:rescue_device/rescue_device.dart';

import '../features/server_upload/server_upload.dart';
import '../features/synchronisation/synchronisation.dart';
import 'app_services.dart';
import 'app_settings.dart';

/// Everything that this phone does with its servers by itself: handing over
/// reports for everybody, and working with the organisations of a member.
///
/// The app uses it while it is open, and `workInBackground` while it is closed.
class ServerWork {
  ServerWork(
    AppServices services, {
    required AppSettings settings,
    required void Function() onUploaded,
    required void Function() onSynchronised,
    int failures = 0,
    DateTime Function() clock = DateTime.now,
  }) : _settings = settings,
       _clock = clock,
       uploads = switch (services.upload) {
         null => null,
         (:final server, :final openStock) => ServerUploads(
           server: server,
           openStock: openStock,
           readInternet: () async => (await services.device.read()).internet,
           onChange: onUploaded,
           failures: failures,
           clock: clock,
         ),
       },
       sync = switch ((services.sync, services.account)) {
         ((:final server, :final openStock), (:final keeper, lock: _)) =>
           OrganisationSync(
             server: server,
             openStock: openStock,
             account: keeper,
             readDevice: services.device.read,
             usesLittleData: () => settings.usesLittleData,
             onChange: onSynchronised,
             failures: failures,
             clock: clock,
           ),
         _ => null,
       };

  /// While nothing waits. The server blocks a phone at once in any case.
  static const _usualRest = Duration(hours: 1);
  static const _longRest = Duration(hours: 12);

  /// Starting the app costs more than asking once more while it is open.
  static const _shortRest = Duration(minutes: 1);

  final AppSettings _settings;
  final DateTime Function() _clock;

  /// Null when this version knows no server, or no centre that could read the
  /// reports.
  final ServerUploads? uploads;

  /// Null when this version knows no server that it could believe.
  final OrganisationSync? sync;

  /// An SOS looks for a way also while nobody looks at the phone. What waits for
  /// an organisation has time until Android finds a good moment.
  void turn({required bool isVisible, required bool hasSos}) {
    uploads?.turn(isOn: isVisible || hasSos);
    sync?.turn(isOn: isVisible);
  }

  void internetChanged() {
    uploads?.internetChanged();
    sync?.internetChanged();
  }

  /// Does what can be done now. The reports first, because one may be an SOS.
  Future<void> workOnce() async {
    await uploads?.workOnce();
    await sync?.workOnce();
  }

  Iterable<DateTime> get _turns =>
      [uploads?.nextWorkAt, sync?.nextWorkAt].nonNulls;

  /// As far as this phone knew the last time that it looked.
  bool get hasWaiting => _turns.isNotEmpty;

  bool get hasUrgent => uploads?.hasUrgent ?? false;

  /// When Android has to start the app. Null when there is nothing to do.
  ///
  /// [isClosing] is true when nothing else would send what waits. Otherwise the
  /// app tried a moment ago, and would only use up the battery.
  PlannedWork? nextWork({required bool isClosing}) {
    // Without a pause the last round worked, or there was nothing to do.
    final failures = max(
      uploads?.nextTryAt == null ? 0 : uploads!.failures,
      sync?.nextTryAt == null ? 0 : sync!.failures,
    );
    if (hasWaiting) {
      final now = _clock();
      final after = _turns
          .map((time) => time.difference(now))
          .reduce((a, b) => a < b ? a : b);
      final shortest = isClosing ? Duration.zero : _shortRest;
      return (
        after: after < shortest ? shortest : after,
        isUrgent: hasUrgent,
        failures: failures,
      );
    }
    if (!(sync?.isMember ?? false)) return null;
    return (
      after: _settings.usesLittleData ? _longRest : _usualRest,
      isUrgent: false,
      failures: failures,
    );
  }

  void dispose() {
    uploads?.dispose();
    sync?.dispose();
  }
}
