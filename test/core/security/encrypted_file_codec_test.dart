import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:rescue/core/security/encrypted_file_codec.dart';

void main() {
  const chunk = 256;
  const tag = 16;
  const header = 28;
  const codec = EncryptedFileCodec(chunkSize: chunk);
  final key = EncryptedFileCodec.newKey();

  late Directory directory;
  late String target;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('codec-test');
    target = p.join(directory.path, 'file.rmev');
  });
  tearDown(() => directory.deleteSync(recursive: true));

  Uint8List content(int length) =>
      Uint8List.fromList(List.generate(length, (i) => (i * 31 + 7) % 251));

  Future<EncryptedFileInfo> encrypt(Uint8List bytes, {int? maxBytes}) {
    final source = File(p.join(directory.path, 'plain'))
      ..writeAsBytesSync(bytes);
    return codec.encryptFile(
      sourcePath: source.path,
      destinationPath: target,
      key: key,
      context: 'att_1/original',
      maxBytes: maxBytes ?? 1 << 20,
    );
  }

  Future<Uint8List> decrypt(
    String hash, {
    Uint8List? withKey,
    String context = 'att_1/original',
  }) {
    return codec.decryptToBytes(
      sourcePath: target,
      key: withKey ?? key,
      context: context,
      expectedContentHash: hash,
    );
  }

  final corrupt = throwsA(isA<EncryptedFileCorruptException>());

  for (final length in [0, 1, chunk - 1, chunk, chunk + 1, chunk * 3]) {
    test('round-trips $length bytes with the expected hash', () async {
      final bytes = content(length);

      final info = await encrypt(bytes);

      final digest = base64UrlEncode(sha256.convert(bytes).bytes);
      expect(info.contentHash, 'sha256:${digest.replaceAll('=', '')}');
      expect(info.plainLength, length);
      expect(info.storedLength, File(target).lengthSync());
      expect(await decrypt(info.contentHash), bytes);
    });
  }

  test('encrypts bytes the same way as files', () async {
    final info = await codec.encryptBytes(
      bytes: content(1000),
      destinationPath: target,
      key: key,
      context: 'att_1/original',
    );

    expect(await decrypt(info.contentHash), content(1000));
  });

  test('does not leave plaintext in the file', () async {
    const secret = 'Two people waiting on higher ground';
    await encrypt(Uint8List.fromList(utf8.encode(secret * 20)));

    final stored = latin1.decode(File(target).readAsBytesSync());
    expect(stored, isNot(contains('higher ground')));
  });

  test('rejects a wrong key and a wrong context', () async {
    final info = await encrypt(content(600));

    await expectLater(
      decrypt(info.contentHash, withKey: EncryptedFileCodec.newKey()),
      corrupt,
    );
    await expectLater(
      decrypt(info.contentHash, context: 'att_2/original'),
      corrupt,
    );
  });

  test('rejects changed, truncated, reordered, and extended files', () async {
    final info = await encrypt(content(chunk * 3));
    final intact = File(target).readAsBytesSync();
    const stored = chunk + tag;

    final changed = Uint8List.fromList(intact)..[header + 5] ^= 1;
    final changedHeader = Uint8List.fromList(intact)..[12] ^= 1;
    final withoutLastChunk = intact.sublist(0, header + stored * 2);
    final cutMidChunk = intact.sublist(0, header + stored * 2 + 40);
    final headerOnly = intact.sublist(0, header);
    final reordered = Uint8List.fromList([
      ...intact.sublist(0, header),
      ...intact.sublist(header + stored, header + stored * 2),
      ...intact.sublist(header, header + stored),
      ...intact.sublist(header + stored * 2),
    ]);
    final extended = Uint8List.fromList([...intact, ...List.filled(40, 0)]);

    for (final damaged in [
      changed,
      changedHeader,
      withoutLastChunk,
      cutMidChunk,
      headerOnly,
      reordered,
      extended,
    ]) {
      File(target).writeAsBytesSync(damaged);
      await expectLater(decrypt(info.contentHash), corrupt);
    }
  });

  test('stops at the size limit and leaves no file behind', () async {
    await expectLater(
      encrypt(content(chunk * 4), maxBytes: chunk * 2),
      throwsA(isA<EncryptedFileTooLargeException>()),
    );

    final names = directory.listSync().map((entry) => p.basename(entry.path));
    expect(names, ['plain']);
  });
}
