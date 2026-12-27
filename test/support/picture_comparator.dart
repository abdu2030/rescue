import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart';

/// Compares pictures the way a person does.
///
/// Windows and Linux draw the edges of letters a little differently. So this
/// compares the average of small squares, in which such edges cancel out.
/// Something that is missing, moved or has another colour does not.
class PictureComparator extends LocalFileComparator {
  PictureComparator(GoldenFileComparator original)
    : super((original as LocalFileComparator).basedir.resolve('_test.dart'));

  static const _square = 4;
  static const _visible = 64;

  /// How many squares may differ on one screen. Another icon makes at least 7
  /// different, and letters that moved by a third of a pixel make none.
  static const tolerance = 4;

  /// The height of the phone in the pictures. A long page has more letters, so
  /// more of their edges differ. What really changed is in one place.
  static const _screen = 640;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final expected = Uint8List.fromList(await getGoldenBytes(golden));
    final difference = differenceBetween(
      decodePng(imageBytes)!,
      decodePng(expected)!,
    );
    if (difference != null && difference <= tolerance) return true;

    final result = await GoldenFileComparator.compareLists(
      imageBytes,
      expected,
    );
    // The four styles of a screen have the same file name.
    final name = golden.pathSegments.skip(1).join('_');
    final message = await generateFailureOutput(
      result,
      Uri(path: name),
      basedir,
    );
    final what = difference == null
        ? 'The picture has another size.'
        : '$difference squares on one screen of the picture differ.';
    // Another kind of error would show up only at the next picture.
    throw TestFailure(
      '$what\n'
      '$message\n'
      'If the change is wanted, look at the new pictures and store them with:\n'
      'flutter test test/pictures --update-goldens',
    );
  }

  /// Stores fewer colours than there are, which makes the files much smaller.
  @override
  Future<void> update(Uri golden, Uint8List imageBytes) {
    final small = quantize(
      decodePng(imageBytes)!,
      numberOfColors: 96,
      method: QuantizeMethod.octree,
    );
    return super.update(golden, encodePng(small, level: 9));
  }

  /// How many squares look different on the screen with the most of them,
  /// wherever that screen begins. Null when the sizes are different.
  static int? differenceBetween(Image a, Image b) {
    if (a.width != b.width || a.height != b.height) return null;
    final rows = <int>[];
    for (var y = 0; y < a.height; y += _square) {
      var different = 0;
      for (var x = 0; x < a.width; x += _square) {
        final first = _average(a, x, y);
        final second = _average(b, x, y);
        for (var i = 0; i < 3; i++) {
          if ((first[i] - second[i]).abs() > _visible) {
            different++;
            break;
          }
        }
      }
      rows.add(different);
    }
    var onScreen = 0;
    var most = 0;
    for (final (index, different) in rows.indexed) {
      onScreen += different;
      if (index >= _screen ~/ _square) {
        onScreen -= rows[index - _screen ~/ _square];
      }
      most = max(most, onScreen);
    }
    return most;
  }

  static List<double> _average(Image image, int left, int top) {
    final sum = [0.0, 0.0, 0.0];
    var count = 0;
    for (var y = top; y < min(top + _square, image.height); y++) {
      for (var x = left; x < min(left + _square, image.width); x++) {
        final pixel = image.getPixel(x, y);
        sum[0] += pixel.r;
        sum[1] += pixel.g;
        sum[2] += pixel.b;
        count++;
      }
    }
    return [for (final value in sum) value / count];
  }
}
