import 'package:material_ui/material_ui.dart';
import 'package:rescue/app/app.dart';
import 'package:rescue/app/app_services.dart';
import 'package:rescue/app/config/app_environment.dart';
import 'package:rescue/core/position/map_point.dart';
import 'package:rescue/core/security/app_lock.dart';
import 'package:rescue/features/incident_reporting/domain/incident_reporting_services.dart';
import 'package:rescue/features/incident_reporting/incident_reporting.dart';
import 'package:rescue/features/offline_maps/offline_maps.dart';
import 'package:rescue/features/public_records/public_records.dart';
import 'package:rescue_device/rescue_device.dart';

import 'account_page.dart';
import 'drawn_map.dart';
import 'evidence_fakes.dart';
import 'fake_account_server.dart';
import 'fake_known_phones.dart';
import 'fake_map_stock.dart';
import 'fake_mesh_transport.dart';
import 'fake_message_stock.dart';
import 'fake_phone_diagnostics.dart';
import 'fake_records.dart';
import 'fake_secure_sessions.dart';
import 'map_on_screen.dart';
import 'maps_on_phone.dart';
import 'memory_device_identities.dart';
import 'memory_secure_store.dart';
import 'public_alerts.dart';
import 'tracking_fakes.dart';

/// The app as everybody gets it, with one saved SOS, one alert, and one saved map.
/// Away from the storage of this computer.
RescueMeshApp guestApp({FakeMeshTransport? transport}) => RescueMeshApp(
  key: UniqueKey(),
  config: AppEnvironmentConfig(
    environment: AppEnvironment.production,
    apiBaseUri: Uri.parse('https://example.invalid'),
  ),
  services: guestServices(
    transport: transport,
    records: recordsOf(
      PublicRecords(
        alerts: [
          floodAlert(
            DateTime.now(),
            endsAt: DateTime.now().add(const Duration(hours: 3)),
          ),
        ],
        maps: [_mapOf('Addis Ababa', version: 2), _mapOf('Adama')],
        places: [
          testPlace(
            confirmedAt: DateTime.now().subtract(const Duration(hours: 2)),
            freePlaces: 60,
          ),
          testPlace(
            id: 'place_flood',
            kind: PlaceKind.hazard,
            name: 'Flood water',
            point: MapPoint(8.9981, 38.7869),
            confirmedAt: DateTime.now(),
            radiusMeters: 400,
            endsAt: DateTime.now().add(const Duration(hours: 4)),
          ),
        ],
        fetchedAt: DateTime.now(),
      ),
    ),
    maps: (
      source: FakeMapSource(),
      openStock: () async => FakeMapStock([
        for (final (version, state) in [
          (2, MapState.active),
          (1, MapState.earlier),
        ])
          StoredMap(
            edition: _mapOf('Addis Ababa', version: version),
            state: state,
            since: DateTime.now(),
          ),
      ]),
    ),
  ),
);

MapEdition _mapOf(String name, {int version = 1}) => editionOf(
  smallestMap,
  areaId: 'download_map_${name.toLowerCase().replaceAll(' ', '_')}',
  name: name,
  version: version,
  madeOn: DateUtils.dateOnly(DateTime.now()).subtract(const Duration(days: 9)),
  endsOn: DateTime.utc(2099),
);

/// A phone that knows [records], and a server that has nothing new.
RecordsWay recordsOf(PublicRecords records) {
  final stock = KnownRecords(records);
  return (server: FakeRecordServer(), openStock: () async => stock);
}

AppServices guestServices({
  bool hasSos = true,
  FakeSosOutbox? sos,
  FakeIncidentTracking? tracking,
  FakeMeshTransport? transport,
  MemorySecureStore? settingsStore,
  UploadWay? upload,
  RecordsWay? records,
  MapsWay? maps,
  SyncWay? sync,
  AccountWay? account,
  RescueDevice device = const _ReadyDevice(),
  Future<void> Function()? closeStorage,
}) => AppServices(
  reportingStorage: IncidentReportingStorage(
    openEncrypted: () async => IncidentReportingServices(
      drafts: FakeDraftStore(),
      sos: sos ?? FakeSosOutbox(),
      evidence: EvidenceServices(
        repository: FakeEvidenceRepository(),
        capture: FakeCaptureSource()..photo = null,
      ),
    ),
  ),
  openTracking: () async =>
      tracking ??
      FakeIncidentTracking([
        if (hasSos)
          trackedSos(updates: [trackedUpdate(savedAt: DateTime.now())]),
      ]),
  diagnostics: FakePhoneDiagnostics(),
  settingsStore: settingsStore ?? MemorySecureStore(),
  transport: transport ?? FakeMeshTransport(),
  sessions: FakeSecureSessions('own'),
  device: device,
  identities: MemoryDeviceIdentities(),
  openKnownPhones: () async => FakeKnownPhones(),
  openMessageStock: () async => FakeMessageStock(),
  upload: upload,
  records: records,
  maps: maps,
  sync: sync,
  closeStorage: closeStorage ?? () async {},
  drawMap: DrawnMap.new,
  account:
      account ??
      (
        keeper: keeperFor(
          FakeAccountServer(clock: DateTime.now)..hasAccount = false,
          store: MemorySecureStore(),
          identities: MemoryDeviceIdentities(),
          serverId: 'dev_nobody',
        ),
        lock: AppLockController(authenticator: FakeUnlock()),
      ),
);

/// Tests have no Android that could answer.
class _ReadyDevice extends RescueDevice {
  const _ReadyDevice();

  @override
  Future<DeviceReading> read() async => readyDevice;

  @override
  Stream<void> get internetChanges => const Stream.empty();

  @override
  Stream<String> get placeLinks => const Stream.empty();

  @override
  Stream<Heading> headingAt({
    required double latitude,
    required double longitude,
  }) => const Stream.empty();
}
