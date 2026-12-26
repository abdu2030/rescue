import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:rescue/features/incident_reporting/data/device_evidence_capture_source.dart';
import 'package:rescue/features/incident_reporting/data/evidence_file_type.dart';
import 'package:rescue/features/incident_reporting/domain/entities/evidence_attachment.dart';
import 'package:rescue/features/incident_reporting/domain/entities/evidence_policy.dart';

void main() {
  Uint8List text(String value) => Uint8List.fromList(value.codeUnits);
  Uint8List media(String brand) => text('\x00\x00\x00\x18ftyp${brand}0000');
  final jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]);
  final zip = Uint8List.fromList([0x50, 0x4B, 0x03, 0x04]);

  test('recognises accepted types from their content', () {
    final accepted = [
      (EvidenceKind.photo, jpeg, 'a.jpg', 'image/jpeg'),
      (EvidenceKind.photo, media('heic'), 'a.heic', 'image/heic'),
      (EvidenceKind.video, media('mp42'), 'a.mp4', 'video/mp4'),
      (EvidenceKind.video, media('qt  '), 'a.mov', 'video/quicktime'),
      (EvidenceKind.voiceNote, media('mp42'), 'a.m4a', 'audio/mp4'),
      (EvidenceKind.audio, text('ID3\x03'), 'a.mp3', 'audio/mpeg'),
      (EvidenceKind.audio, text('RIFF0000WAVE'), 'a.wav', 'audio/wav'),
      (
        EvidenceKind.audio,
        Uint8List.fromList([0xFF, 0xF1]),
        'a.aac',
        'audio/aac',
      ),
      (
        EvidenceKind.audio,
        Uint8List.fromList([0xFF, 0xFB]),
        'a.mp3',
        'audio/mpeg',
      ),
      (EvidenceKind.document, text('%PDF-1.7'), 'a.pdf', 'application/pdf'),
      (EvidenceKind.document, text('Notes'), 'a.TXT', 'text/plain'),
    ];

    for (final (kind, header, name, expected) in accepted) {
      expect(evidenceMimeType(kind, header, name), expected, reason: name);
    }
    expect(
      evidenceMimeType(EvidenceKind.document, zip, 'a.docx'),
      contains('wordprocessingml'),
    );
  });

  test('refuses content that does not match, whatever the name says', () {
    final refused = [
      (EvidenceKind.photo, zip, 'app-package.jpg'),
      (EvidenceKind.document, zip, 'app.apk'),
      (EvidenceKind.document, text('MZ\x00\x01'), 'program.txt'),
      (EvidenceKind.document, text('MZ\x00\x01'), 'program.exe'),
      (EvidenceKind.video, media('heic'), 'a.mp4'),
      (EvidenceKind.audio, jpeg.sublist(1), 'a.mp3'),
      (EvidenceKind.photo, Uint8List(0), 'a.jpg'),
    ];

    for (final (kind, header, name) in refused) {
      expect(evidenceMimeType(kind, header, name), isNull, reason: name);
    }
  });

  group('copying a picked file', () {
    late Directory directory;
    late File target;

    setUp(() {
      directory = Directory.systemTemp.createTempSync('copy-test');
      target = File(p.join(directory.path, 'copy'));
    });
    tearDown(() => directory.deleteSync(recursive: true));

    test('writes the whole file', () async {
      final source = Stream.fromIterable([
        [1, 2],
        [3],
      ]);

      await copyWithLimit(source, target, maxBytes: 3);

      expect(target.readAsBytesSync(), [1, 2, 3]);
    });

    test('leaves nothing behind when too large or interrupted', () async {
      await expectLater(
        copyWithLimit(Stream.value([1, 2, 3, 4]), target, maxBytes: 3),
        throwsA(
          isA<EvidenceException>().having(
            (error) => error.reason,
            'reason',
            EvidenceFailureReason.fileTooLarge,
          ),
        ),
      );
      expect(target.existsSync(), isFalse);

      await expectLater(
        copyWithLimit(
          Stream.error(const FileSystemException()),
          target,
          maxBytes: 3,
        ),
        throwsA(isA<FileSystemException>()),
      );
      expect(target.existsSync(), isFalse);
    });
  });
}
