import 'package:rescue_device/rescue_device.dart';

import '../core/persistence/device_storage.dart';
import '../features/delivery_tracking/delivery_tracking.dart';
import '../features/diagnostics/diagnostics.dart';
import '../features/incident_reporting/incident_reporting.dart';
import 'config/app_environment.dart';

/// Connects the features to the one encrypted storage of this phone.
class AppServices {
  const AppServices({
    required this.reportingStorage,
    required this.openTracking,
    required this.diagnostics,
    this.device = const RescueDevice(),
  });

  factory AppServices.onDevice(AppEnvironmentConfig config) {
    const device = RescueDevice();
    final storage = SharedDeviceStorage(
      // Only production builds may create reports that count as real.
      isExercise: !config.usesProductionData,
    );
    return AppServices(
      reportingStorage: IncidentReportingStorage.onDevice(
        storage.open,
        readDevice: device.read,
      ),
      openTracking: () async => StoredIncidentTracking(await storage.open()),
      diagnostics: DevicePhoneDiagnostics(
        openStorage: storage.open,
        environment: config.environment.name,
      ),
    );
  }

  final IncidentReportingStorage reportingStorage;

  /// Throws while the encrypted storage cannot be opened.
  final Future<IncidentTracking> Function() openTracking;
  final PhoneDiagnostics diagnostics;
  final RescueDevice device;
}
