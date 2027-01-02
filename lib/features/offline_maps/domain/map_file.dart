import 'dart:typed_data';

import '../../../core/position/map_point.dart';
import 'shown_map.dart';

/// The beginning of a map file says where everything in it is.
const mapHeadBytes = 127;

/// The beginning and the first list of a map are read in one piece.
const _firstPartBytes = 16384;
const _highestZoom = 22;

/// Whether the app can draw this file: a PMTiles archive, version 3, with vector
/// tiles. The server has the same rules, see `docs/protocol/map-packages-v1.md`.
///
/// [head] has the first [mapHeadBytes] of a file with [size] bytes.
bool isMapFile(Uint8List head, int size) => frameOfMap(head, size) != null;

/// What the file covers, or null when it is not one that the app can draw.
MapFrame? frameOfMap(Uint8List head, int size) {
  if (head.length < mapHeadBytes ||
      String.fromCharCodes(head, 0, 7) != 'PMTiles' ||
      head[7] != 3) {
    return null;
  }
  final data = ByteData.sublistView(head);
  ({int from, int length}) placeAt(int at) => (
    from: data.getUint64(at, Endian.little),
    length: data.getUint64(at + 8, Endian.little),
  );
  final list = placeAt(8);
  final tiles = placeAt(56);
  // A number that is too large for Dart becomes negative.
  final isInside = [list, placeAt(24), placeAt(40), tiles].every(
    (place) =>
        place.length == 0 ||
        place.from >= mapHeadBytes &&
            place.length > 0 &&
            place.length <= size - place.from,
  );
  int degrees(int at) => data.getInt32(at, Endian.little);
  final (west, south) = (degrees(102), degrees(106));
  final (east, north) = (degrees(110), degrees(114));
  final isGood =
      isInside &&
      list.length > 0 &&
      list.from + list.length <= _firstPartBytes &&
      tiles.length > 0 &&
      // Not packed, or with gzip.
      [head[97], head[98]].every((it) => it == 1 || it == 2) &&
      // Vector tiles. Pictures would need far more space.
      head[99] == 1 &&
      head[100] <= head[101] &&
      head[101] <= _highestZoom &&
      west >= -1800000000 &&
      west < east &&
      east <= 1800000000 &&
      south >= -900000000 &&
      south < north &&
      north <= 900000000;
  return isGood
      ? MapFrame(
          southWest: MapPoint.e7(south, west),
          northEast: MapPoint.e7(north, east),
          minZoom: head[100],
          maxZoom: head[101],
        )
      : null;
}
