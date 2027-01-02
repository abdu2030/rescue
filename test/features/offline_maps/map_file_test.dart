import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/features/offline_maps/domain/map_file.dart';

import '../../support/maps_on_phone.dart';

void main() {
  test('the smallest map is one, and only when it is complete', () {
    final map = smallestMap;
    expect(map, hasLength(mapFixture['bytes']));
    expect('${sha256.convert(map)}', mapFixture['sha256']);
    expect(isMapFile(map, map.length), isTrue);
    final head = Uint8List.sublistView(map, 0, mapHeadBytes);
    expect(isMapFile(head, map.length), isTrue);
    expect(isMapFile(head, map.length - 1), isFalse);
    expect(isMapFile(Uint8List.sublistView(head, 1), map.length), isFalse);
    expect(isMapFile(Uint8List(0), 0), isFalse);
  });

  test('the first list is in the part that is read first', () {
    final map = smallestMap;
    final data = ByteData.sublistView(map);
    final from = data.getUint64(8, Endian.little);
    for (final (end, isMap) in [(16384, true), (16385, false)]) {
      data.setUint64(16, end - from, Endian.little);
      expect(isMapFile(map, 1000000), isMap, reason: '$end');
    }
  });

  for (final broken in (mapFixture['broken']! as List).cast<Map>()) {
    test('a file is no map when it ${broken['what']}', () {
      final map = smallestMap;
      final hex = broken['hex'] as String;
      for (var i = 0; i < hex.length; i += 2) {
        map[(broken['at'] as int) + i ~/ 2] = int.parse(
          hex.substring(i, i + 2),
          radix: 16,
        );
      }
      expect(isMapFile(map, map.length), isFalse);
    });
  }
}
