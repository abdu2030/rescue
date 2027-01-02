import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:rescue/core/persistence/device_storage.dart';
import 'package:rescue/core/persistence/evidence_store.dart';
import 'package:rescue/core/persistence/local_database.dart';
import 'package:rescue/core/persistence/repositories.dart';
import 'package:rescue/core/protocol/incident_payload.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/security/database_key.dart';
import 'package:rescue/core/security/envelope_signing.dart';
import 'package:rescue/features/incident_reporting/data/incident_reporting_storage.dart';
import 'package:rescue/features/incident_reporting/domain/entities/evidence_attachment.dart';
import 'package:rescue/features/incident_reporting/domain/entities/incident_report_draft.dart';
import 'package:rescue/features/incident_reporting/domain/entities/sos_answer.dart';
import 'package:rescue/features/incident_reporting/domain/incident_reporting_services.dart';
import 'package:rescue_device/device_reading.dart';

import '../../../support/damaged_database.dart';
import '../../../support/evidence_fakes.dart';
import '../../../support/fake_positions.dart';
import '../../../support/memory_secure_store.dart';

void main() {
  late Directory directory;
  late MemorySecureStore secureStore;
  late DateTime now;
  late Future<DeviceReading> Function() readDevice;
  final opened = <IncidentReportingServices, DeviceStorage>{};

  // Some tests read the file over a second connection on purpose.
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  setUp(() {
    directory = Directory.systemTemp.createTempSync('storage-test');
    secureStore = MemorySecureStore();
    now = DateTime.utc(2026, 8, 7, 12);
    readDevice = () async => const DeviceReading(batteryPercent: 37);
  });
  tearDown(() async {
    for (final storage in opened.values) {
      await storage.close();
    }
    opened.clear();
    directory.deleteSync(recursive: true);
  });

  Future<IncidentReportingServices> open({File? legacyDraftFile}) async {
    final storage = await openDeviceStorage(
      supportDirectory: Directory(p.join(directory.path, 'support')),
      secureStore: secureStore,
      isExercise: true,
      clock: () => now,
    );
    final services = await openEncryptedIncidentReporting(
      storage,
      temporaryDirectory: Directory(p.join(directory.path, 'temporary')),
      readDevice: readDevice,
      legacyDraftFile: legacyDraftFile,
      clock: () => now,
    );
    opened[services] = storage;
    return services;
  }

  Future<void> close(IncidentReportingServices services) async {
    await opened.remove(services)!.close();
  }

  Future<EvidenceAttachment> addDocument(
    IncidentReportingServices services,
    String draftId,
  ) async {
    final file = File(
      p.join(directory.path, 'temporary', 'rescuemesh-evidence', 'note.txt'),
    )..writeAsStringSync('Bridge is blocked');
    return services.evidence!.repository
        .store(
          draftId,
          CapturedEvidence(
            kind: EvidenceKind.document,
            origin: EvidenceOrigin.importedFromDevice,
            path: file.path,
            displayName: 'note.txt',
          ),
        )
        .last;
  }

  /// Reads the outbox over its own connection, like the next start of the app.
  Future<T> readStore<T>(
    Future<T> Function(RescueMeshDatabase database) read,
  ) async {
    final database = RescueMeshDatabase.openEncrypted(
      key: await SecureStorageDatabaseKeyRepository(
        store: secureStore,
      ).loadOrCreate(databaseExists: true),
      file: File(
        p.join(directory.path, 'support', 'rescuemesh', 'rescuemesh.sqlite'),
      ),
    );
    try {
      return await read(database);
    } finally {
      await database.close();
    }
  }

  Future<List<StoredMessage>> dueMessages() => readStore(
    (database) => DriftRescueMeshLocalStore(database).dueOutbound(now),
  );

  Map<String, Object?> decode(String json) =>
      jsonDecode(json) as Map<String, Object?>;

  List<String> evidenceFiles() => Directory(
    p.join(directory.path, 'support', 'rescuemesh', 'evidence'),
  ).listSync().map((entry) => p.basename(entry.path)).toList();

  test('restores a draft and its evidence after a restart', () async {
    final first = await open();
    final draft = IncidentReportDraft(description: 'Smoke on the third floor');
    first.drafts.saveDraft(draft);
    await first.drafts.flush();
    await addDocument(first, draft.draftId);
    await close(first);

    final second = await open();
    final restored = second.drafts.unfinished.single;

    expect(restored.draftId, draft.draftId);
    expect(restored.description, 'Smoke on the third floor');
    expect(second.drafts.interruptedDraftId, draft.draftId);
    final evidence = await second.evidence!.repository.attachmentsFor(
      draft.draftId,
    );
    expect(evidence.single.displayName, 'note.txt');
  });

  test('combines quick edits and keeps the last one', () async {
    final first = await open();
    final draft = IncidentReportDraft();
    for (final text in ['F', 'Fi', 'Fir', 'Fire']) {
      first.drafts.saveDraft(draft.copyWith(description: text));
    }
    await first.drafts.flush();
    await close(first);

    final restored = (await open()).drafts.unfinished.single;
    expect(restored.description, 'Fire');
  });

  test('keeps several unfinished reports apart', () async {
    final first = await open();
    final flood = IncidentReportDraft(type: IncidentType.flood);
    final fire = IncidentReportDraft(type: IncidentType.fire);
    // The second begins before the first is written.
    first.drafts
      ..saveDraft(flood.copyWith(description: 'Water in the street'))
      ..saveDraft(fire);
    await first.drafts.flush();
    await addDocument(first, flood.draftId);
    now = now.add(const Duration(minutes: 1));
    first.drafts.saveDraft(fire.copyWith(description: 'Smoke'));
    await first.drafts.flush();
    await close(first);

    final second = await open();
    expect(
      {
        for (final draft in second.drafts.unfinished)
          draft.draftId: draft.description,
      },
      {flood.draftId: 'Water in the street', fire.draftId: 'Smoke'},
    );
    expect(second.drafts.interruptedDraftId, fire.draftId);

    // Submitting one takes nothing from the other.
    await second.drafts.completeDraft(fire.draftId);
    final message = (await dueMessages()).single.payloadJson;
    expect(message, contains('Smoke'));
    expect(message, isNot(contains('note.txt')));
    await close(second);
    final third = await open();
    expect(third.drafts.unfinished.single.draftId, flood.draftId);
    expect(
      await third.evidence!.repository.attachmentsFor(flood.draftId),
      hasLength(1),
    );
  });

  test('a draft that failed to store is stored with the next one', () async {
    final services = await open();
    final database = opened[services]!.database;
    await database.customStatement('''
      CREATE TRIGGER full BEFORE INSERT ON incident_drafts
      BEGIN SELECT RAISE(ABORT, 'full'); END
    ''');
    services.drafts.saveDraft(IncidentReportDraft(description: 'First'));
    await expectLater(services.drafts.flush(), throwsA(anything));

    await database.customStatement('DROP TRIGGER full');
    services.drafts.saveDraft(IncidentReportDraft(description: 'Second'));
    await services.drafts.flush();
    await close(services);

    final stored = (await open()).drafts.unfinished;
    expect(
      stored.map((draft) => draft.description),
      unorderedEquals(['First', 'Second']),
    );
  });

  test('a saved report keeps its evidence and the next one is empty', () async {
    final first = await open();
    final draft = IncidentReportDraft();
    first.drafts.saveDraft(draft);
    await first.drafts.flush();
    await addDocument(first, draft.draftId);
    await first.drafts.completeDraft(draft.draftId);
    expect(first.drafts.unfinished, isEmpty);
    await close(first);

    // Saved reports do not expire like unfinished drafts do.
    now = now.add(const Duration(days: 30));
    final second = await open();

    expect(second.drafts.unfinished, isEmpty);
    final evidence = await second.evidence!.repository.attachmentsFor(
      draft.draftId,
    );
    expect(evidence, hasLength(1));
    expect(evidenceFiles(), hasLength(1));
  });

  test('queues exactly what the person reported, with its evidence', () async {
    final services = await open();
    final draft = IncidentReportDraft(
      type: IncidentType.flood,
      urgency: IncidentUrgency.high,
      description: 'ውሃ እየጨመረ ነው',
      place: const ReportedPlace(words: ' Behind the school '),
      reportedAt: DateTime.utc(2026, 8, 7, 11, 30),
      peopleAffected: 4,
      hasInjuredOrTrapped: true,
      hasAccessibilityNeeds: false,
      hasImmediateHazard: true,
    );
    services.drafts.saveDraft(draft);
    await services.drafts.flush();
    final attachment = await addDocument(services, draft.draftId);
    final saved = await services.drafts.completeDraft(draft.draftId);

    final message = (await dueMessages()).single;
    final payload = decode(message.payloadJson);
    final envelope = MessageEnvelope.fromJson(decode(message.envelopeJson));
    expect(message.payloadType, 'incident.report.created.v1');
    expect(message.priority, 'urgent');
    expect(await hasValidSignature(envelope), isTrue);
    expect(envelope.matchesPayload(payload), isTrue);
    expect(payload, {
      'incidentId': saved.incidentId,
      'revisionId': startsWith('rev_'),
      'revisionNumber': 1,
      'reporterScope': 'guest',
      'incidentType': 'flood',
      'urgency': 'high',
      'capturedAt': '2026-08-07T11:30:00.000Z',
      'location': {
        'source': 'reporterDescription',
        'description': 'Behind the school',
      },
      'description': 'ውሃ እየጨመረ ነው',
      'peopleAffected': 4,
      'hasInjuredOrTrapped': true,
      'hasAccessibilityNeeds': false,
      'hasImmediateHazard': true,
      'visibility': 'authorisedResponders',
      'evidence': [
        {
          'attachmentId': attachment.attachmentId,
          'kind': 'document',
          'origin': 'importedFromDevice',
          'files': [
            {
              'variant': 'original',
              'mimeType': 'text/plain',
              'byteLength': 17,
              'contentHash': attachment.variants.single.contentHash,
            },
          ],
        },
      ],
    });
  });

  test('leaves out what the person did not say, and guesses nothing', () async {
    final services = await open();
    final draft = IncidentReportDraft(
      type: IncidentType.fire,
      reportedAt: DateTime.utc(2026, 8, 7, 11, 30),
    );
    services.drafts.saveDraft(draft);
    final saved = await services.drafts.completeDraft(draft.draftId);

    final message = (await dueMessages()).single;
    expect(decode(message.payloadJson), {
      'incidentId': saved.incidentId,
      'revisionId': startsWith('rev_'),
      'revisionNumber': 1,
      'reporterScope': 'guest',
      'incidentType': 'fire',
      'capturedAt': '2026-08-07T11:30:00.000Z',
      'location': {'source': 'unknown'},
      'visibility': 'authorisedResponders',
      'evidence': isEmpty,
    });
    // It must not wait because nobody said how urgent it is.
    expect(message.priority, 'urgent');
  });

  test('says when there can be more people', () async {
    final services = await open();
    final draft = IncidentReportDraft(
      type: IncidentType.road,
      peopleAffected: 6,
      isPeopleMinimum: true,
    );
    services.drafts.saveDraft(draft);
    await services.drafts.completeDraft(draft.draftId);

    final payload = decode((await dueMessages()).single.payloadJson);
    expect(payload['peopleAffected'], 6);
    expect(payload['peopleAffectedIsMinimum'], isTrue);
  });

  test('an SOS is on disk as soon as saving completes', () async {
    final services = await open();
    final saved = await services.sos!.save(
      languageCode: 'am',
      findPlace: unknownPlace,
    );

    // The first connection is still open, as if the app was killed.
    expect(await dueMessages(), isEmpty);
    now = now.add(sosCancelWindow);
    final message = (await dueMessages()).single;
    expect(message.incidentId, saved.incidentId);
    expect(saved.batteryPercent, 37);
    expect(message.priority, 'critical');
    expect(decode(message.payloadJson), {
      'incidentId': saved.incidentId,
      'revisionId': startsWith('rev_'),
      'revisionNumber': 1,
      'reporterScope': 'guest',
      'batteryPercent': 37,
      'capturedAt': '2026-08-07T12:00:00.000Z',
      'language': 'am',
      'location': {'source': 'unknown'},
    });

    expect(
      await services.sos!.cancel(saved.incidentId),
      SosCancellation.removed,
    );
    expect(await dueMessages(), isEmpty);
  });

  test('answers are added to an SOS, and safety ends it', () async {
    final sos = (await open()).sos!;
    final saved = await sos.save(languageCode: 'am', findPlace: unknownPlace);
    for (final answer in const [
      WhatHappened(IncidentType.buildingCollapse),
      CanYouMove(PersonMobility.trapped),
      HowManyPeople(6, orMore: true),
      IsDangerNear(isNear: false),
      WhereYouAre(ReportedPlace(words: 'Behind the school')),
    ]) {
      await sos.add(saved.incidentId, answer);
    }

    expect(await dueMessages(), isEmpty, reason: 'it can still be cancelled');
    now = now.add(sosCancelWindow);
    final messages = await dueMessages();
    expect(
      [for (final message in messages) decode(message.payloadJson)['changes']],
      [
        null,
        {'incidentType': 'buildingCollapse'},
        {'mobility': 'trapped'},
        {'peopleAffected': 6, 'peopleAffectedIsMinimum': true},
        {'hasImmediateHazard': false},
        {
          'location': {
            'source': 'reporterDescription',
            'description': 'Behind the school',
          },
        },
      ],
    );

    await sos.end(saved.incidentId);
    expect(decode((await dueMessages()).last.payloadJson), {
      'incidentId': saved.incidentId,
      'revisionId': startsWith('rev_'),
      'parentRevisionId': startsWith('rev_'),
      'revisionNumber': 7,
      'reporterScope': 'guest',
      'reason': 'noLongerNeeded',
    });
  });

  test('an SOS can be saved when the clean-up fails', () async {
    // The folder for temporary files cannot be created.
    File(p.join(directory.path, 'temporary')).writeAsStringSync('');
    final services = await open();
    await services.sos!.save(languageCode: 'am', findPlace: unknownPlace);
    now = now.add(sosCancelWindow);
    expect(await dueMessages(), hasLength(1));
  });

  test('an SOS does not wait for a battery level that never comes', () async {
    readDevice = () => Completer<DeviceReading>().future;
    final services = await open();
    await services.sos!.save(languageCode: 'am', findPlace: unknownPlace);
    now = now.add(sosCancelWindow);
    final message = (await dueMessages()).single;
    expect(decode(message.payloadJson), isNot(contains('batteryPercent')));
  });

  test('queues reports that an earlier version only marked as saved', () async {
    final first = await open();
    final draft = IncidentReportDraft(
      description: 'Bridge is blocked',
      reportedAt: DateTime.utc(2026, 8, 6, 9),
    );
    first.drafts.saveDraft(draft);
    await first.drafts.flush();
    await readStore(
      (database) => database.customStatement(
        "UPDATE incident_drafts SET status = 'saved'",
      ),
    );
    await close(first);

    await close(await open());
    final message = (await dueMessages()).single;
    expect(decode(message.payloadJson)['description'], 'Bridge is blocked');
    expect(
      decode(message.payloadJson)['capturedAt'],
      '2026-08-06T09:00:00.000Z',
    );

    // The next start must not queue it a second time.
    await close(await open());
    expect(await dueMessages(), hasLength(1));
    final left = await readStore(
      (database) => DriftEvidenceStore(database).savedDraftsWithoutIncident(),
    );
    expect(left, isEmpty);
  });

  test('deletes an unfinished draft and its evidence after 72 hours', () async {
    final first = await open();
    final draft = IncidentReportDraft();
    first.drafts.saveDraft(draft);
    await first.drafts.flush();
    await addDocument(first, draft.draftId);
    await close(first);

    now = now.add(const Duration(hours: 71));
    final second = await open();
    expect(second.drafts.unfinished.single.draftId, draft.draftId);
    expect(evidenceFiles(), hasLength(1));
    await close(second);

    now = now.add(const Duration(hours: 2));
    final third = await open();
    expect(third.drafts.unfinished, isEmpty);
    expect(evidenceFiles(), isEmpty);
  });

  test('moves an earlier plaintext draft into encrypted storage', () async {
    final legacy = File(p.join(directory.path, 'draft.v1.json'))
      ..writeAsStringSync(
        jsonEncode({
          'type': 'Flood',
          'urgency': 'Needs help soon',
          'visibilityPreference': 'Share with nearby relay devices',
          'description': 'Old',
          'hasPhoto': true,
        }),
      );

    final first = await open(legacyDraftFile: legacy);
    expect(first.drafts.unfinished.single.description, 'Old');
    expect(legacy.existsSync(), isFalse);
    await close(first);

    final draft = (await open()).drafts.unfinished.single;
    expect(draft.type, IncidentType.flood);
    expect(draft.urgency, IncidentUrgency.soon);
    expect(draft.visibilityPreference, IncidentVisibility.relayDevices);
  });

  test('an unfinished report and its evidence survive damage', () async {
    final first = await open();
    final draft = IncidentReportDraft(description: 'Smoke on the third floor');
    first.drafts.saveDraft(draft);
    await first.drafts.flush();
    final added = await addDocument(first, draft.draftId);
    await close(first);
    final files = evidenceFiles();
    final page = await readStore((database) async {
      final row = await database
          .customSelect(
            "SELECT rootpage FROM sqlite_master WHERE name = 'audit_events'",
          )
          .getSingle();
      return row.data.values.single as int;
    });
    damagePage(
      File(
        p.join(directory.path, 'support', 'rescuemesh', 'rescuemesh.sqlite'),
      ),
      page,
    );

    final second = await open();
    expect(opened[second]!.putAsideAt, now);
    expect(
      second.drafts.unfinished.single.description,
      'Smoke on the third floor',
    );
    final kept = await second.evidence!.repository.attachmentsFor(
      draft.draftId,
    );
    expect(kept.single.attachmentId, added.attachmentId);
    expect(evidenceFiles(), files);
    // It can still be queued with its evidence.
    await second.drafts.completeDraft(draft.draftId);
    expect(
      (await dueMessages()).single.payloadJson,
      contains(added.attachmentId),
    );
  });

  test('sets unreadable data aside when its key is lost', () async {
    final first = await open();
    first.drafts.saveDraft(IncidentReportDraft());
    await first.drafts.flush();
    await close(first);
    secureStore.values.clear();

    final second = await open();
    second.drafts.saveDraft(IncidentReportDraft(description: 'New report'));
    await second.drafts.flush();

    final names = Directory(
      p.join(directory.path, 'support'),
    ).listSync().map((entry) => p.basename(entry.path));
    expect(names, contains(startsWith('rescuemesh-unreadable-')));
    expect(names, contains('rescuemesh'));
  });

  group('when encrypted storage cannot open', () {
    test('keeps the draft in memory, refuses evidence, and retries', () async {
      var isBroken = true;
      final working = FakeDraftStore();
      final storage = IncidentReportingStorage(
        openEncrypted: () async {
          if (isBroken) throw StateError('no secure storage');
          return IncidentReportingServices(drafts: working);
        },
      );

      final fallback = await storage.open();
      expect(fallback.drafts.isDurable, isFalse);
      expect(fallback.evidence, isNull);
      expect(fallback.sos, isNull);
      final kept = IncidentReportDraft(description: 'Kept');
      fallback.drafts
        ..saveDraft(IncidentReportDraft(description: 'Kept too'))
        ..saveDraft(kept);
      await expectLater(
        fallback.drafts.completeDraft(kept.draftId),
        throwsA(isA<StateError>()),
      );

      isBroken = false;
      final recovered = await storage.open();
      expect(recovered.drafts, same(working));
      expect(working.unfinished.map((draft) => draft.description), [
        'Kept too',
        'Kept',
      ]);
      expect(await storage.open(), same(recovered));
    });
  });
}
