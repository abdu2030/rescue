import 'package:rescue_device/rescue_device.dart';
import 'package:rescue_map/rescue_map.dart';
import 'package:rescue_mesh_transport/nearby_transport.dart';
import 'package:rescue_mesh_transport/noise_sessions.dart';

import '../core/network/server_connection.dart';
import '../core/persistence/device_storage.dart';
import '../core/protocol/phone_capabilities.dart';
import '../core/security/app_lock.dart';
import '../core/security/device_identity.dart';
import '../core/security/envelope_signing.dart';
import '../core/security/server_keys.dart';
import '../features/account/account.dart';
import '../features/delivery_tracking/delivery_tracking.dart';
import '../features/diagnostics/diagnostics.dart';
import '../features/incident_reporting/incident_reporting.dart';
import '../features/mesh_status/mesh_status.dart';
import '../features/offline_maps/offline_maps.dart';
import '../features/public_records/public_records.dart';
import '../features/server_upload/server_upload.dart';
import '../features/synchronisation/synchronisation.dart';
import 'config/app_environment.dart';

/// The way to the coordination centre over the internet, and what is handed over.
typedef UploadWay = ({
  CoordinationServer server,
  Future<UploadStock> Function() openStock,
});

/// The way to what the server tells everybody, and what is known of it here.
typedef RecordsWay = ({
  RecordServer server,
  Future<RecordsStock> Function() openStock,
});

/// The way to the organisations of a member, and what waits for them.
typedef SyncWay = ({SyncServer server, Future<SyncStock> Function() openStock});

/// The way to the files of the maps, and the maps on this phone.
typedef MapsWay = ({MapSource source, Future<MapStock> Function() openStock});

/// Who is signed in, and what keeps their organisation's data closed.
typedef AccountWay = ({AccountKeeper keeper, AppLockController lock});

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
    this.records,
    this.maps,
    this.sync,
    this.account,
    this.closeStorage = _nothing,
    this.device = const RescueDevice(),
    this.transport = const NearbyTransport(),
    this.sessions = const NoiseSessions(),
    this.drawMap = RescueMapView.new,
  });

  /// [hasScreen] is false when Android started the app only for some work.
  factory AppServices.onDevice(
    AppEnvironmentConfig config, {
    bool hasScreen = true,
  }) {
    const device = RescueDevice();
    final isExercise = !config.usesProductionData;
    final serverKeys = switch (config.centreServerId) {
      null => null,
      final builtIn => ServerKeys(builtIn),
    };
    final storage = SharedDeviceStorage(
      // Only production builds may create reports that count as real.
      isExercise: isExercise,
      centreKey: config.centreKey,
      serverKeys: serverKeys,
      beforeOpening: hasScreen ? device.endWorkWithoutScreen : null,
      isBrief: !hasScreen,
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
            ServerConnection(address),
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
      records: switch ((config.apiBaseUri, serverKeys)) {
        (final address?, final keys?) => (
          server: HttpRecordServer(
            ServerConnection(address),
            keys: keys,
            isExercise: isExercise,
          ),
          openStock: () async =>
              StoredRecords((await storage.open()).messages, keys: keys),
        ),
        _ => null,
      },
      maps: switch ((config.apiBaseUri, serverKeys)) {
        // Only a server that this app believes can say which map is right.
        (final address?, _?) => (
          source: HttpMapSource(ServerConnection(address)),
          openStock: () async {
            final opened = await storage.open();
            return StoredMaps(opened.database, directory: opened.mapsDirectory);
          },
        ),
        _ => null,
      },
      sync: switch ((config.apiBaseUri, serverKeys)) {
        (final address?, final keys?) => (
          server: HttpSyncServer(ServerConnection(address), keys: keys),
          openStock: () async => StoredSyncStock(
            (await storage.open()).messages,
            signer: DeviceEnvelopeSigner(identities),
            isExercise: isExercise,
          ),
        ),
        _ => null,
      },
      closeStorage: storage.close,
      account: switch ((config.apiBaseUri, serverKeys)) {
        // Without a server that this app believes, nobody can be registered.
        (final address?, final keys?) => (
          keeper: AccountKeeper(
            server: HttpAccountServer(ServerConnection(address)),
            store: SecureAccountStore(secureStore),
            identities: identities,
            describe: () async => (
              platform: 'android',
              appVersion: (await device.read()).appVersion ?? 'unknown',
              capabilities: PhoneCapabilities.ofThisVersion(
                takes: await (await storage.open()).inbox.takes(),
              ),
            ),
            keys: keys,
            isExercise: isExercise,
          ),
          lock: AppLockController(
            authenticator: LocalAuthDeviceUnlockAuthenticator(),
          ),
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

  /// Null when this version knows no server that it could believe.
  final RecordsWay? records;

  /// Null in the same case.
  final MapsWay? maps;

  /// Null in the same case.
  final SyncWay? sync;

  /// Null in the same case.
  final AccountWay? account;

  /// For work without a screen, which ends while the process may go on.
  final Future<void> Function() closeStorage;
  final RescueDevice device;

  /// Reaches phones nearby. Another radio can replace it here.
  final MeshTransport transport;

  /// Protects what is sent to them.
  final SecureSessions sessions;

  /// Draws the saved maps.
  final MapDrawer drawMap;

  static Future<void> _nothing() async {}
}
