import 'package:rescue_device/rescue_device.dart';

import '../core/persistence/device_storage.dart';
import '../features/delivery_tracking/delivery_tracking.dart';
import '../features/incident_reporting/incident_reporting.dart';

/// Connects the features to the one encrypted storage of this phone.
class AppServices {
  const AppServices({
    required this.reportingStorage,
    required this.openTracking,
  });

  /// [isExercise] marks everything written by this app as practice.
  factory AppServices.onDevice({required bool isExercise}) {
    final storage = SharedDeviceStorage(isExercise: isExercise);
    return AppServices(
      reportingStorage: IncidentReportingStorage.onDevice(
        storage.open,
        readDevice: const RescueDevice().read,
      ),
      openTracking: () async => StoredIncidentTracking(await storage.open()),
    );
  }

  final IncidentReportingStorage reportingStorage;

  /// Throws while the encrypted storage cannot be opened.
  final Future<IncidentTracking> Function() openTracking;
}
