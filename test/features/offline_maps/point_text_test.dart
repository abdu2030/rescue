import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/position/map_point.dart';
import 'package:rescue/features/offline_maps/offline_maps.dart';

void main() {
  final square = MapPoint(9.0105, 38.7613);

  test('a place becomes a short text with a link', () {
    expect(
      pointText(square, name: 'Meskel Square shelter'),
      'Meskel Square shelter\n'
      '9.01050, 38.76130\n'
      'geo:9.01050,38.76130?z=17',
    );
    // One SMS has room for 70 letters in Amharic.
    expect(pointText(square).length, lessThan(70));
  });

  test('the text opens the same point on another phone', () {
    for (final point in [
      square,
      MapPoint(-1.28641, 36.81722),
      MapPoint(9.00001, -0.00002),
      MapPoint(-89.99999, 179.99999),
    ]) {
      // A name with numbers must not win.
      for (final name in [null, 'School 12', '9.5, 8.25', 'Road 4.123, no 5']) {
        final read = pointIn(pointText(point, name: name))!;
        expect(read.distanceTo(point), lessThan(1), reason: '$point $name');
      }
    }
  });

  for (final text in [
    'geo:9.0105,38.7613',
    'geo:9.0105,38.7613;u=35',
    'geo:0,0?q=9.0105,38.7613(Meskel)',
    'geo:9.5,38.5?z=12&q=9.0105%2C38.7613',
    'We are here: 9.0105, 38.7613. Come quickly!',
    '9.0105 38.7613',
    '9.0105;38.7613',
    'https://maps.google.com/?q=9.0105,38.7613',
    'https://www.google.com/maps/search/?api=1&query=9.0105%2C38.7613',
    'https://www.google.com/maps/place/X/@9.1,38.1,17z/data=!3d9.0105!4d38.7613',
    'https://www.google.com/maps/@9.0105,38.7613,15z',
    'https://www.openstreetmap.org/?mlat=9.0105&mlon=38.7613#map=17/9.2/38.2',
    'https://www.openstreetmap.org/#map=17/9.0105/38.7613',
  ]) {
    test('reads $text', () {
      expect(pointIn(text)!.distanceTo(square), lessThan(1));
    });
  }

  for (final text in [
    '',
    'Call me',
    '0911 223344',
    'geo:0,0?q=Meskel+Square',
    'geo:91.5,38.7',
    '91.01050, 38.76130',
    '9.01050, 181.76130',
    'At 12.30, 5 people',
    '192.168.10.125',
    '1.234.567, 8.901.234',
    '9.0105, 38.7613.22',
  ]) {
    test('finds no position in "$text"', () => expect(pointIn(text), isNull));
  }
}
