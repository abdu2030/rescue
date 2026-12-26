import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:rescue/features/incident_reporting/data/evidence_media_processor.dart';
import 'package:rescue/features/incident_reporting/domain/entities/evidence_attachment.dart';

void main() {
  late Directory directory;

  setUp(() => directory = Directory.systemTemp.createTempSync('media-test'));
  tearDown(() => directory.deleteSync(recursive: true));

  Future<List<DerivedMedia>> derive(Uint8List bytes) {
    final file = File(p.join(directory.path, 'photo'))..writeAsBytesSync(bytes);
    return const DeviceEvidenceMediaProcessor().derive(
      EvidenceKind.photo,
      file.path,
      directory,
    );
  }

  test('makes smaller upright copies without camera or GPS data', () async {
    final photo = img.Image(width: 2000, height: 1000);
    img.fill(photo, color: img.ColorRgb8(120, 60, 30));
    photo.exif.imageIfd['Make'] = 'TestCamera';
    photo.exif.imageIfd['Orientation'] = 6;
    photo.exif.gpsIfd['GPSLatitudeRef'] = img.IfdValueAscii('N');
    final source = img.encodeJpg(photo);
    // Guards the test itself: the source must carry what should be removed.
    final sourceExif = img.decodeJpgExif(source)!;
    expect(sourceExif.imageIfd.hasMake, isTrue);
    expect(sourceExif.gpsIfd.hasGPSLatitudeRef, isTrue);

    final variants = await derive(source);

    expect(variants.map((variant) => variant.kind), [
      EvidenceVariantKind.transfer,
      EvidenceVariantKind.thumbnail,
    ]);
    // Orientation 6 means the stored pixels are rotated by a quarter turn.
    expect((variants[0].width, variants[0].height), (800, 1600));
    expect((variants[1].width, variants[1].height), (160, 320));
    for (final variant in variants) {
      final exif = img.decodeJpgExif(variant.bytes!);
      expect(exif == null || exif.isEmpty, isTrue);
      expect(
        String.fromCharCodes(variant.bytes!),
        isNot(contains('TestCamera')),
      );
    }
  });

  test('gives no copies for damaged or unsupported photos', () async {
    expect(await derive(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0x00])), isEmpty);
    expect(await derive(Uint8List.fromList('not a photo'.codeUnits)), isEmpty);
  });
}
