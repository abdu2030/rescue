import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart';

import '../support/picture_comparator.dart';

void main() {
  /// A long white page with black squares at [places].
  Image page(List<(int, int)> places, {int height = 3200}) {
    final image = Image(width: 360, height: height);
    fill(image, color: ColorRgb8(255, 255, 255));
    for (final (x, y) in places) {
      fillRect(
        image,
        x1: x,
        y1: y,
        x2: x + 3,
        y2: y + 3,
        color: ColorRgb8(0, 0, 0),
      );
    }
    return image;
  }

  int? difference(List<(int, int)> places) =>
      PictureComparator.differenceBetween(page(places), page(const []));

  test('edges of letters all over a long page are no difference', () {
    expect(difference(const []), 0);
    final spread = [for (var y = 0; y < 3200; y += 200) (40, y)];
    expect(spread, hasLength(16));
    expect(difference(spread), lessThanOrEqualTo(PictureComparator.tolerance));
  });

  test('another icon is a difference, wherever it is on the page', () {
    for (final top in [0, 620, 632, 640, 1276, 3172]) {
      final icon = [for (var i = 0; i < 7; i++) (40 + 4 * i, top + 4 * i)];
      expect(difference(icon), 7, reason: '$top');
    }
  });

  test('another size is always a difference', () {
    expect(
      PictureComparator.differenceBetween(
        page(const []),
        page(const [], height: 3196),
      ),
      isNull,
    );
  });
}
