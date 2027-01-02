import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:rescue/core/persistence/device_storage.dart';
import 'package:rescue/core/protocol/incident_payload.dart';
import 'package:rescue/core/protocol/receipt_state.dart';
import 'package:rescue/features/delivery_tracking/data/stored_incident_tracking.dart';
import 'package:rescue/features/diagnostics/diagnostics.dart';
import 'package:rescue/features/diagnostics/domain/diagnostic_report.dart';
import 'package:rescue/features/incident_reporting/data/incident_reporting_storage.dart';
import 'package:rescue/features/incident_reporting/domain/entities/evidence_attachment.dart';
import 'package:rescue/features/incident_reporting/domain/entities/incident_report_draft.dart';
import 'package:rescue/features/server_upload/server_upload.dart';
import 'package:rescue_device/rescue_device.dart';
import 'package:rescue_mesh_transport/mesh_transport.dart';

import '../../../support/fake_phone_diagnostics.dart';
import '../../../support/fake_positions.dart';
import '../../../support/memory_secure_store.dart';

void main() {
  late Directory directory;
  late MemorySecureStore secureStore;
  late DeviceStorage storage;
  late DateTime now;

  setUp(() async {
    directory = Directory.systemTemp.createTempSync('diagnostics-test');
    secureStore = MemorySecureStore();
    now = DateTime.utc(2026, 8, 7, 12, 30);
    storage = await openDeviceStorage(
      supportDirectory: directory,
      secureStore: secureStore,
      isExercise: true,
      clock: () => now,
    );
  });
  tearDown(() async {
    await storage.close();
    directory.deleteSync(recursive: true);
  });

  DevicePhoneDiagnostics diagnostics([
    Future<DeviceStorage> Function()? openStorage,
  ]) => DevicePhoneDiagnostics(
    openStorage: openStorage ?? () async => storage,
    environment: 'development',
    device: const _FakeDevice(),
    clock: () => now,
  );

  test('the export contains nothing that was planted', () async {
    const name = 'Almaz Bekele';
    const place = 'Low crossing near Bole';
    const text = 'Two people on the roof';
    const phone = '+251911234567';
    const fileName = 'Almaz passport.txt';

    final services = await openEncryptedIncidentReporting(
      storage,
      temporaryDirectory: Directory(p.join(directory.path, 'temporary')),
      readDevice: () async => readyDevice,
      clock: () => now,
    );
    final draft = IncidentReportDraft(
      place: const ReportedPlace(words: place),
      description: '$text. $name, $phone',
    );
    services.drafts.saveDraft(draft);
    await services.drafts.flush();
    final captured = File(p.join(directory.path, 'note.txt'))
      ..writeAsStringSync(text);
    await services.evidence!.repository
        .store(
          draft.draftId,
          CapturedEvidence(
            kind: EvidenceKind.document,
            origin: EvidenceOrigin.importedFromDevice,
            path: captured.path,
            displayName: fileName,
          ),
        )
        .drain<void>();
    final report = await services.drafts.completeDraft(draft.draftId);
    final sos = await services.sos!.save(
      languageCode: 'am',
      findPlace: unknownPlace,
    );
    // A second report that is still being written.
    services.drafts.saveDraft(IncidentReportDraft(description: text));
    await services.drafts.flush();

    final status = await diagnostics().read();
    final export = diagnosticReport(status, nearbyStatus(), null);

    // It does describe this storage.
    expect(export, contains('Reports waiting: 2'));
    expect(export, contains('Unfinished reports: 1'));
    expect(export, contains('Evidence files: 1'));
    expect(status.stored!.messages, {ReceiptState.queued: 2});

    final planted = <String>{
      name,
      ...name.split(' '),
      place,
      'Bole',
      text,
      'roof',
      phone,
      fileName,
      directory.path,
      report.incidentId,
      sos.incidentId,
      report.shortCode,
      sos.shortCode,
    };
    // Every id, hash, key, and text in the database.
    for (final MapEntry(key: table, value: columns) in const {
      'outbound_messages': [
        'envelope_id',
        'message_id',
        'payload_hash',
        'signature_key_id',
        'envelope_json',
        'payload_json',
      ],
      'incident_revisions': ['revision_id', 'actor_id', 'revision_json'],
      'audit_events': ['event_id', 'event_hash', 'event_json'],
      'incident_drafts': ['draft_id', 'draft_json'],
      'evidence_attachments': ['attachment_id', 'display_name'],
      'evidence_variants': ['file_name', 'content_hash', 'file_key'],
    }.entries) {
      final rows = await storage.database
          .customSelect('SELECT * FROM $table')
          .get();
      expect(rows, isNotEmpty, reason: table);
      for (final row in rows) {
        for (final column in columns) {
          final value = row.data[column];
          planted.addAll(value is Uint8List ? _encodings(value) : ['$value']);
        }
      }
    }
    // And every key and identity in the secure storage.
    expect(secureStore.values, isNotEmpty);
    planted.addAll(secureStore.values.values);

    for (final secret in planted) {
      expect(secret.length, greaterThan(3));
      expect(
        export.toLowerCase(),
        isNot(contains(secret.toLowerCase())),
        reason: secret,
      );
    }
  });

  test('announces a deleted report, and never its own measurement', () async {
    final services = await openEncryptedIncidentReporting(
      storage,
      temporaryDirectory: Directory(p.join(directory.path, 'temporary')),
      readDevice: () async => readyDevice,
      clock: () => now,
    );
    final sos = await services.sos!.save(
      languageCode: 'am',
      findPlace: unknownPlace,
    );
    await pumpEventQueue();

    var changes = 0;
    final listening = diagnostics().changes.listen((_) => changes++);
    addTearDown(listening.cancel);
    await pumpEventQueue();
    // Stores a new level of the battery each time. Announcing that would lead to
    // measurements without end.
    for (var i = 0; i < 3; i++) {
      now = now.add(const Duration(minutes: 11));
      expect((await diagnostics().read()).stored!.waitingReports, 1);
    }
    await pumpEventQueue();
    expect(changes, 0);

    await StoredIncidentTracking(storage).remove(sos.incidentId);
    await pumpEventQueue();
    expect(changes, greaterThan(0));
    expect((await diagnostics().read()).stored!.waitingReports, 0);
  });

  test('has the same few lines for every phone', () {
    final lines = diagnosticReport(
      phoneStatus(),
      nearbyStatus(),
      null,
    ).split('\n');
    expect(
      [
        for (final line in lines)
          if (line.contains(': ')) line.split(': ').first,
      ],
      [
        'Report format',
        'Created',
        'App',
        'Environment',
        'System',
        'Phone model',
        'Free space',
        'Battery',
        'Charging',
        'Internet',
        'Microphone allowed',
        'Finding the position',
        'Nearby phones',
        'Server',
        'Can save reports',
        'Space kept for an SOS',
        'Database version',
        'Storage damage found',
        'Unfinished reports',
        'Reports waiting',
        'Refused receipts',
        'Reports carried for others',
        'Cancelled reports of others',
        'Files carried for others',
        'Size of files carried for others',
        'Messages that came more than once',
        'Evidence files',
        'Evidence size',
        'Battery use with the app open',
      ],
    );
    expect(lines, contains('Created: 2026-08-07 12:30 UTC'));
    expect(lines, contains('Free space: 12.0 GB'));
    expect(lines, contains('Battery use with the app open: not known'));
  });

  test('says how the search for phones nearby is doing', () {
    for (final (nearby, words) in [
      (nearbyStatus(), 'looking for them, connected to 2'),
      (nearbyStatus(connected: null, problem: 8032), 'problem 8032'),
      (nearbyStatus(connected: null), 'starting'),
      (nearbyStatus(isOn: false, connected: null), 'switched off'),
      (
        nearbyStatus(state: TransportState.permissionBlocked, connected: null),
        'permissionBlocked',
      ),
      (nearbyStatus(state: null, connected: null), 'not known'),
    ]) {
      expect(
        diagnosticReport(phoneStatus(), nearby, null).split('\n'),
        contains('Nearby phones: $words'),
      );
    }
  });

  test('says how the server is doing, but not where it is', () {
    final answeredAt = DateTime.utc(2026, 8, 7, 12, 14);
    for (final (server, words) in [
      (null, 'no address'),
      (serverStatus(), 'no answer yet'),
      (
        serverStatus(answeredAt: answeredAt),
        'last answer 2026-08-07 12:14 UTC',
      ),
      (
        serverStatus(
          answeredAt: answeredAt,
          problem: ServerProblem.notBelieved,
          nextTryAt: answeredAt,
        ),
        'problem notBelieved, last answer 2026-08-07 12:14 UTC',
      ),
    ]) {
      expect(
        diagnosticReport(phoneStatus(), nearbyStatus(), server).split('\n'),
        contains('Server: $words'),
      );
    }
  });

  test('a report waits until it is removed or expired', () async {
    Future<int> waiting() async => (await diagnostics().read()).waitingReports;

    final services = await openEncryptedIncidentReporting(
      storage,
      temporaryDirectory: Directory(p.join(directory.path, 'temporary')),
      readDevice: () async => readyDevice,
      clock: () => now,
    );
    final sos = await services.sos!.save(
      languageCode: 'en',
      findPlace: unknownPlace,
    );
    expect(await waiting(), 1);
    await StoredIncidentTracking(storage).remove(sos.incidentId);
    expect(await waiting(), 0);

    await services.sos!.save(languageCode: 'en', findPlace: unknownPlace);
    expect(await waiting(), 1);
    now = now.add(const Duration(days: 4));
    expect(await waiting(), 0);
  });

  test('names the kind of storage problem, not its message', () async {
    final status = await diagnostics(
      () async => throw const FormatException('Almaz Bekele'),
    ).read();
    expect(status.canSave, isFalse);
    expect(status.device.batteryPercent, readyDevice.batteryPercent);
    final export = diagnosticReport(status, nearbyStatus(), null);
    expect(export, contains('Storage problem: FormatException'));
    expect(export, isNot(contains('Almaz')));
  });

  test('records the battery level', () async {
    for (var minute = 0; minute <= 30; minute += 10) {
      await diagnostics().read();
      now = now.add(const Duration(minutes: 10));
    }
    final use = (await diagnostics().read()).stored!.batteryUse!;
    expect(use.percentPerHour, 0);
    expect(use.measured, const Duration(minutes: 40));
  });
}

List<String> _encodings(Uint8List bytes) => [
  base64Encode(bytes),
  base64UrlEncode(bytes).replaceAll('=', ''),
  bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join(),
  bytes.join(', '),
];

class _FakeDevice extends RescueDevice {
  const _FakeDevice();

  @override
  Future<DeviceReading> read() async => readyDevice;

  @override
  Future<bool> openSettings(SettingsPage page) async => true;

  @override
  Future<bool> shareText(String text) async => true;

  @override
  Future<bool> openDialer(String number) async => true;

  @override
  Future<bool> setSilent({required bool isSilent}) async => true;
}
