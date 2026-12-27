import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:rescue/core/persistence/evidence_store.dart';
import 'package:rescue/core/persistence/local_database.dart';
import 'package:rescue/features/incident_reporting/data/encrypted_evidence_vault.dart';
import 'package:rescue/features/incident_reporting/data/evidence_media_processor.dart';
import 'package:rescue/features/incident_reporting/domain/entities/evidence_attachment.dart';
import 'package:rescue/features/incident_reporting/domain/entities/evidence_policy.dart';

void main() {
  late Directory directory;
  late Directory evidence;
  late Directory work;
  late RescueMeshDatabase database;
  late DriftEvidenceStore records;
  late _FakeMediaProcessor media;

  EncryptedEvidenceVault createVault([
    EvidencePolicy policy = const EvidencePolicy(),
    int? freeBytes,
  ]) {
    return EncryptedEvidenceVault(
      records: records,
      evidenceDirectory: evidence,
      workDirectory: work,
      mediaProcessor: media,
      policy: policy,
      freeBytes: () async => freeBytes,
      clock: () => DateTime.utc(2026, 8, 7, 12),
    );
  }

  setUp(() async {
    directory = Directory.systemTemp.createTempSync('vault-test');
    evidence = Directory(p.join(directory.path, 'evidence'))..createSync();
    work = Directory(p.join(directory.path, 'work'))..createSync();
    database = RescueMeshDatabase.memory();
    records = DriftEvidenceStore(database);
    media = _FakeMediaProcessor();
    await records.upsertDraft(
      draftId: 'drf_1',
      draftJson: '{}',
      now: DateTime.utc(2026, 8, 7, 12),
    );
  });
  tearDown(() async {
    await database.close();
    directory.deleteSync(recursive: true);
  });

  CapturedEvidence capture(
    EvidenceKind kind,
    List<int> bytes, {
    String name = 'file',
  }) {
    final file = File(p.join(work.path, 'capture'))..writeAsBytesSync(bytes);
    return CapturedEvidence(
      kind: kind,
      origin: EvidenceOrigin.capturedInApp,
      path: file.path,
      displayName: name,
    );
  }

  List<int> photo([int length = 200]) => [
    0xFF,
    0xD8,
    0xFF,
    0xE0,
    ...utf8.encode('SECRET-PLACE' * 20).take(length - 4),
  ];

  List<File> filesIn(Directory folder) =>
      folder.listSync(recursive: true).whereType<File>().toList();

  Matcher failsWith(EvidenceFailureReason reason) => throwsA(
    isA<EvidenceException>().having((error) => error.reason, 'reason', reason),
  );

  test('stores the original first, then adds the smaller copies', () async {
    media.result = [_thumbnail, _transfer];

    final results = await createVault()
        .store('drf_1', capture(EvidenceKind.photo, photo()))
        .toList();

    expect(results, hasLength(2));
    expect(results.first.variants.single.kind, EvidenceVariantKind.original);
    expect(results.first.byteLength, 200);
    expect(results.last.variants, hasLength(3));
    expect(results.last.hasThumbnail, isTrue);
  });

  test('leaves no readable evidence on disk', () async {
    media.result = [_thumbnail, _transfer];

    await createVault()
        .store('drf_1', capture(EvidenceKind.photo, photo()))
        .drain<void>();

    expect(filesIn(work), isEmpty);
    expect(filesIn(evidence), hasLength(3));
    for (final file in filesIn(evidence)) {
      final text = latin1.decode(file.readAsBytesSync());
      expect(text, isNot(contains('SECRET')), reason: file.path);
      expect(text, isNot(contains('THUMB')), reason: file.path);
    }
  });

  test('returns the decrypted thumbnail', () async {
    media.result = [_thumbnail];
    final vault = createVault();
    final stored = await vault
        .store('drf_1', capture(EvidenceKind.photo, photo()))
        .last;

    final bytes = await vault.thumbnail(stored.attachmentId);

    expect(utf8.decode(bytes!), 'THUMB-BYTES');
  });

  test('keeps the original when no smaller copy can be made', () async {
    media.error = StateError('decoder failed');

    final results = <EvidenceAttachment>[];
    final stream = createVault().store(
      'drf_1',
      capture(EvidenceKind.photo, photo()),
    );
    await stream.forEach(results.add).catchError((_) {});

    expect(results.single.keepsOriginal, isTrue);
    expect(filesIn(work), isEmpty);
    expect(await records.attachmentsForDraft('drf_1'), hasLength(1));
  });

  group('oversized files', () {
    const policy = EvidencePolicy(maxPhotoBytes: 100, maxDocumentBytes: 100);

    test('keep only the compressed copy, made once', () async {
      media.result = [_transfer];

      final results = await createVault(
        policy,
      ).store('drf_1', capture(EvidenceKind.photo, photo())).toList();

      expect(results.single.keepsOriginal, isFalse);
      expect(results.single.variants.single.kind, EvidenceVariantKind.transfer);
      expect(media.calls, 1);
    });

    test('are refused when they cannot be compressed enough', () async {
      await expectLater(
        createVault(
          policy,
        ).store('drf_1', capture(EvidenceKind.photo, photo())).toList(),
        failsWith(EvidenceFailureReason.fileTooLarge),
      );
      await expectLater(
        createVault(policy)
            .store(
              'drf_1',
              capture(
                EvidenceKind.document,
                utf8.encode('text ' * 50),
                name: 'note.txt',
              ),
            )
            .toList(),
        failsWith(EvidenceFailureReason.fileTooLarge),
      );
      expect(filesIn(work), isEmpty);
      expect(filesIn(evidence), isEmpty);
    });
  });

  test('refuses empty, unsupported, and missing files', () async {
    final vault = createVault();

    await expectLater(
      vault.store('drf_1', capture(EvidenceKind.photo, [])).toList(),
      failsWith(EvidenceFailureReason.emptyFile),
    );
    await expectLater(
      vault
          .store('drf_1', capture(EvidenceKind.photo, utf8.encode('text')))
          .toList(),
      failsWith(EvidenceFailureReason.unsupportedType),
    );
    final missing = capture(EvidenceKind.photo, photo());
    File(missing.path).deleteSync();
    await expectLater(
      vault.store('drf_1', missing).toList(),
      failsWith(EvidenceFailureReason.captureFailed),
    );
    expect(filesIn(evidence), isEmpty);
  });

  test('enforces file count, report size, and total size', () async {
    Future<void> add(EvidencePolicy policy) => createVault(
      policy,
    ).store('drf_1', capture(EvidenceKind.photo, photo())).drain<void>();
    await add(const EvidencePolicy());

    await expectLater(
      add(const EvidencePolicy(maxFilesPerReport: 1)),
      failsWith(EvidenceFailureReason.tooManyFiles),
    );
    await expectLater(
      add(const EvidencePolicy(maxReportBytes: 399)),
      failsWith(EvidenceFailureReason.reportStorageFull),
    );
    await expectLater(
      add(const EvidencePolicy(maxTotalBytes: 399)),
      failsWith(EvidenceFailureReason.appStorageFull),
    );
    expect(filesIn(evidence), hasLength(1));
  });

  test('refuses files when the phone is almost full', () async {
    const policy = EvidencePolicy(minFreeBytes: 1000);
    await expectLater(
      createVault(
        policy,
        1199,
      ).store('drf_1', capture(EvidenceKind.photo, photo())).toList(),
      failsWith(EvidenceFailureReason.deviceStorageLow),
    );
    expect(filesIn(work), isEmpty);
    expect(filesIn(evidence), isEmpty);

    await createVault(
      policy,
      1200,
    ).store('drf_1', capture(EvidenceKind.photo, photo())).toList();
    expect(filesIn(evidence), isNotEmpty);
  });

  test('two files added together cannot share the last place', () async {
    final vault = createVault(const EvidencePolicy(maxFilesPerReport: 1));
    CapturedEvidence named(String name) {
      final file = File(p.join(work.path, name))..writeAsBytesSync(photo());
      return CapturedEvidence(
        kind: EvidenceKind.photo,
        origin: EvidenceOrigin.capturedInApp,
        path: file.path,
        displayName: name,
      );
    }

    final results = await Future.wait([
      for (final name in ['a', 'b'])
        vault
            .store('drf_1', named(name))
            .drain<Object?>('stored')
            .catchError((Object error) => (error as EvidenceException).reason),
    ]);

    expect(
      results,
      unorderedEquals(['stored', EvidenceFailureReason.tooManyFiles]),
    );
  });

  test('removing evidence deletes its files and records', () async {
    media.result = [_thumbnail, _transfer];
    final vault = createVault();
    final stored = await vault
        .store('drf_1', capture(EvidenceKind.photo, photo()))
        .last;

    await vault.remove(stored.attachmentId);

    expect(await vault.attachmentsFor('drf_1'), isEmpty);
    expect(await vault.thumbnail(stored.attachmentId), isNull);
    expect(filesIn(evidence), isEmpty);
  });

  test('removal while copies are being made leaves nothing behind', () async {
    media
      ..result = [_thumbnail, _transfer]
      ..ready = Completer<void>();
    final vault = createVault();

    await for (final stored in vault.store(
      'drf_1',
      capture(EvidenceKind.photo, photo()),
    )) {
      await vault.remove(stored.attachmentId);
      media.ready!.complete();
    }

    expect(await vault.attachmentsFor('drf_1'), isEmpty);
    expect(filesIn(evidence), isEmpty);
  });

  test('clean-up removes leftovers and keeps stored evidence', () async {
    final vault = createVault();
    await vault
        .store('drf_1', capture(EvidenceKind.photo, photo()))
        .drain<void>();
    final kept = filesIn(evidence).single.path;
    File(p.join(work.path, 'interrupted.jpg')).writeAsBytesSync(photo());
    File(p.join(evidence.path, 'att_x.original.rmev')).writeAsStringSync('x');
    File(p.join(evidence.path, 'att_y.rmev.part')).writeAsStringSync('y');

    await vault.cleanUp();

    expect(filesIn(work), isEmpty);
    expect(filesIn(evidence).single.path, kept);
  });
}

final _thumbnail = DerivedMedia.bytes(
  EvidenceVariantKind.thumbnail,
  'image/jpeg',
  Uint8List.fromList(utf8.encode('THUMB-BYTES')),
);

final _transfer = DerivedMedia.bytes(
  EvidenceVariantKind.transfer,
  'image/jpeg',
  Uint8List.fromList(utf8.encode('SECRET-TRANSFER')),
);

class _FakeMediaProcessor implements EvidenceMediaProcessor {
  List<DerivedMedia> result = const [];
  Object? error;
  Completer<void>? ready;
  int calls = 0;

  @override
  Future<List<DerivedMedia>> derive(
    EvidenceKind kind,
    String sourcePath,
    Directory workDirectory,
  ) async {
    calls++;
    await ready?.future;
    final error = this.error;
    if (error != null) throw error;
    return result;
  }
}
