import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:rescue/features/incident_reporting/data/incident_reporting_storage.dart';
import 'package:rescue/features/incident_reporting/domain/entities/evidence_attachment.dart';
import 'package:rescue/features/incident_reporting/domain/entities/incident_report_draft.dart';
import 'package:rescue/features/incident_reporting/domain/incident_reporting_services.dart';

import '../../../support/evidence_fakes.dart';
import '../../../support/memory_secure_store.dart';

void main() {
  late Directory directory;
  late MemorySecureStore secureStore;
  late DateTime now;
  final opened = <IncidentReportingServices>[];

  setUp(() {
    directory = Directory.systemTemp.createTempSync('storage-test');
    secureStore = MemorySecureStore();
    now = DateTime.utc(2026, 8, 7, 12);
  });
  tearDown(() async {
    for (final services in opened) {
      await services.close();
    }
    opened.clear();
    directory.deleteSync(recursive: true);
  });

  Future<IncidentReportingServices> open({File? legacyDraftFile}) async {
    final services = await openEncryptedIncidentReporting(
      supportDirectory: Directory(p.join(directory.path, 'support')),
      temporaryDirectory: Directory(p.join(directory.path, 'temporary')),
      secureStore: secureStore,
      legacyDraftFile: legacyDraftFile,
      clock: () => now,
    );
    opened.add(services);
    return services;
  }

  Future<void> close(IncidentReportingServices services) async {
    opened.remove(services);
    await services.close();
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
    final restored = second.drafts.restoreDraft();

    expect(restored?.draftId, draft.draftId);
    expect(restored?.description, 'Smoke on the third floor');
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

    final restored = (await open()).drafts.restoreDraft();
    expect(restored?.description, 'Fire');
  });

  test('a saved report keeps its evidence and the next one is empty', () async {
    final first = await open();
    final draft = IncidentReportDraft();
    first.drafts.saveDraft(draft);
    await first.drafts.flush();
    await addDocument(first, draft.draftId);
    await first.drafts.completeDraft();
    expect(first.drafts.restoreDraft(), isNull);
    await close(first);

    // Saved reports do not expire like unfinished drafts do.
    now = now.add(const Duration(days: 30));
    final second = await open();

    expect(second.drafts.restoreDraft(), isNull);
    final evidence = await second.evidence!.repository.attachmentsFor(
      draft.draftId,
    );
    expect(evidence, hasLength(1));
    expect(evidenceFiles(), hasLength(1));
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
    expect(second.drafts.restoreDraft()?.draftId, draft.draftId);
    expect(evidenceFiles(), hasLength(1));
    await close(second);

    now = now.add(const Duration(hours: 2));
    final third = await open();
    expect(third.drafts.restoreDraft(), isNull);
    expect(evidenceFiles(), isEmpty);
  });

  test('moves an earlier plaintext draft into encrypted storage', () async {
    final legacy = File(p.join(directory.path, 'draft.v1.json'))
      ..writeAsStringSync(
        jsonEncode({'type': 'Flood', 'description': 'Old', 'hasPhoto': true}),
      );

    final first = await open(legacyDraftFile: legacy);
    expect(first.drafts.restoreDraft()?.description, 'Old');
    expect(legacy.existsSync(), isFalse);
    await close(first);

    expect((await open()).drafts.restoreDraft()?.type, 'Flood');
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
      p.join(directory.path, 'support', 'rescuemesh'),
    ).listSync().map((entry) => p.basename(entry.path));
    expect(names, contains(startsWith('rescuemesh.sqlite.unreadable-')));
    expect(names, contains('rescuemesh.sqlite'));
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
      fallback.drafts.saveDraft(IncidentReportDraft(description: 'Kept'));
      await expectLater(
        fallback.drafts.completeDraft(),
        throwsA(isA<StateError>()),
      );

      isBroken = false;
      final recovered = await storage.open();
      expect(recovered.drafts, same(working));
      expect(working.draft?.description, 'Kept');
      expect(await storage.open(), same(recovered));
    });
  });
}
