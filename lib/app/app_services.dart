import 'package:rescue_device/rescue_device.dart';
import 'package:rescue_mesh_transport/nearby_transport.dart';

import '../core/persistence/device_storage.dart';
import '../core/security/device_identity.dart';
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
    required this.settingsStore,
    this.device = const RescueDevice(),
    this.transport = const NearbyTransport(),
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
      settingsStore: FlutterSecureKeyValueStore(),
    );
  }

  final IncidentReportingStorage reportingStorage;

  /// Throws while the encrypted storage cannot be opened.
  final Future<IncidentTracking> Function() openTracking;
  final PhoneDiagnostics diagnostics;

  /// Keeps how the person wants to use the app.
  final SecureKeyValueStore settingsStore;
  final RescueDevice device;

  /// Reaches phones nearby. Another radio can replace it here.
  final MeshTransport transport;
}
