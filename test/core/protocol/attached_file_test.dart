import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/persistence/file_pieces.dart';
import 'package:rescue/core/protocol/attached_file.dart';
import 'package:rescue/core/protocol/canonical_json.dart';
import 'package:rescue/core/protocol/compact_form.dart';
import 'package:rescue/core/protocol/message_envelope.dart';

import '../../support/open_sealed.dart';

void main() {
  final fixture =
      jsonDecode(
            File(
              'docs/protocol/fixtures/incident-attachment-envelope.v1.1.json',
            ).readAsStringSync(),
          )
          as Map<String, Object?>;
  final travels = fixture['sealed']! as Map<String, Object?>;
  final described = travels['file']! as Map<String, Object?>;
  final data = Uint8List.fromList(
    List.generate(described['bytes']! as int, (place) => place % 251),
  );

  test('describes the file of the published example the same way', () async {
    final folder = Directory.systemTemp.createTempSync('attached-file');
    addTearDown(() => folder.deleteSync(recursive: true));
    final stored = File('${folder.path}/file')..writeAsBytesSync(data);
    final file = await describeFile(stored);
    expect(file.toJson(), {'file': described});
    expect(file.count, 2);

    const piece = AttachedFile.pieceBytes;
    final read = AttachedFile.fromPayload(travels);
    final (first, last) = (data.sublist(0, piece), data.sublist(piece));
    expect((read.isPiece(0, first), read.isPiece(1, last)), (true, true));
    expect((read.isPiece(1, first), read.isPiece(0, last)), (false, false));
    expect((read.isPiece(-1, first), read.isPiece(2, last)), (false, false));
    expect(read.isPiece(1, last..[5] ^= 1), isFalse);
  });

  test('only the centre gets the key', () async {
    final centre = await TestCentre.create();
    final envelope = MessageEnvelope.fromJson(
      fixture['envelope']! as Map<String, Object?>,
    );
    expect(
      await centre.open((envelope: envelope, payload: travels['sealed']!)),
      fixture['payload'],
    );
  });

  test('the description of the largest file fits into one message', () {
    // Hashes cannot be made smaller, so these are real ones.
    final pieces = Uint8List.fromList([
      for (var i = 0; i < AttachedFile.countFor(AttachedFile.mostBytes); i++)
        ...sha256.convert([i, i >> 8]).bytes,
    ]);
    final payload = {
      ...travels,
      'file': {
        ...described,
        'bytes': AttachedFile.mostBytes,
        'pieces': base64UrlOf(pieces),
      },
    };
    expect(AttachedFile.fromPayload(payload).count, 256);
    final text = canonicalizeJson([fixture['envelope'], payload]);
    expect(text.length, lessThan(maxTextEnvelopeBytes));
  });
}
