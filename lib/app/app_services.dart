import 'package:rescue_device/rescue_device.dart';
import 'package:rescue_mesh_transport/nearby_transport.dart';
import 'package:rescue_mesh_transport/noise_sessions.dart';

import '../core/persistence/device_storage.dart';
import '../core/security/device_identity.dart';
import '../core/security/envelope_signing.dart';
import '../features/delivery_tracking/delivery_tracking.dart';
import '../features/diagnostics/diagnostics.dart';
import '../features/incident_reporting/incident_reporting.dart';
import '../features/mesh_status/mesh_status.dart';
import '../features/server_upload/server_upload.dart';
import 'config/app_environment.dart';

/// The way to the coordination centre over the internet, and what is handed over.
typedef UploadWay = ({
  CoordinationServer server,
  Future<UploadStock> Function() openStock,
});

/// Connects the features to the one encrypted storage of this phone.
class AppServices {
  const AppServices({
    required this.reportingStorage,
    required this.openTracking,
    required this.diagnostics,
    required this.settingsStore,
    required this.identities,
    required this.openKnownPhones,
    required this.openMessageStock,
    this.upload,
    this.device = const RescueDevice(),
    this.transport = const NearbyTransport(),
    this.sessions = const NoiseSessions(),
  });

  factory AppServices.onDevice(AppEnvironmentConfig config) {
    const device = RescueDevice();
    final storage = SharedDeviceStorage(
      // Only production builds may create reports that count as real.
      isExercise: !config.usesProductionData,
      centreKey: config.centreKey,
      centreServerId: config.centreServerId,
    );
    final secureStore = FlutterSecureKeyValueStore();
    final identities = SecureStorageDeviceIdentityRepository(
      store: secureStore,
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
      settingsStore: secureStore,
      identities: identities,
      openKnownPhones: () async =>
          StoredKnownPhones((await storage.open()).database),
      openMessageStock: () async {
        final opened = await storage.open();
        return StoredMessageStock(
          opened.database,
          inbox: opened.inbox,
          outgoing: opened.outgoing,
          files: StoredFileStock(
            own: opened.outgoingFiles,
            carried: opened.carriedFiles,
          ),
        );
      },
      upload: switch (config.apiBaseUri) {
        // Without the key of a centre, no report leaves this phone.
        final address? when config.centreKey != null => (
          server: HttpCoordinationServer(
            address,
            signer: DeviceEnvelopeSigner(identities),
          ),
          openStock: () async {
            final opened = await storage.open();
            return StoredUploadStock(
              opened.database,
              inbox: opened.inbox,
              outgoing: opened.outgoing,
            );
          },
        ),
        _ => null,
      },
    );
  }

  final IncidentReportingStorage reportingStorage;

  /// Throws while the encrypted storage cannot be opened.
  final Future<IncidentTracking> Function() openTracking;
  final PhoneDiagnostics diagnostics;

  /// Keeps how the person wants to use the app.
  final SecureKeyValueStore settingsStore;

  /// The key that proves which device this is.
  final DeviceIdentityRepository identities;

  /// Throws while the encrypted storage cannot be opened.
  final Future<KnownPhones> Function() openKnownPhones;

  /// Throws while the encrypted storage cannot be opened.
  final Future<MessageStock> Function() openMessageStock;

  /// Null when this version knows no server, or no centre that could read the
  /// reports.
  final UploadWay? upload;
  final RescueDevice device;

  /// Reaches phones nearby. Another radio can replace it here.
  final MeshTransport transport;

  /// Protects what is sent to them.
  final SecureSessions sessions;
}
