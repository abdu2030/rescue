import '../../../core/position/map_point.dart';

/// A place as a text that goes to another phone with any other app, also as an
/// SMS. It needs no internet on either side (MAP-008).
///
/// The last line is a link that Android opens with a map app, or with this one.
/// The numbers above it can be read out over a telephone.
String pointText(MapPoint point, {String? name}) {
  final numbers = numbersOf(point);
  return [?name, numbers, 'geo:${numbers.replaceAll(' ', '')}?z=17'].join('\n');
}

/// With five digits, which is about a metre.
String numbersOf(MapPoint point) =>
    '${point.latitude.toStringAsFixed(5)}, '
    '${point.longitude.toStringAsFixed(5)}';

/// Finds a point in what somebody received: the text of this app, a `geo:` link, a
/// link of a usual map page, or two numbers. Null when there is none.
MapPoint? pointIn(String text) {
  for (final pattern in _patterns) {
    for (final match in pattern.allMatches(text)) {
      final latitude = double.tryParse(match[1]!);
      final longitude = double.tryParse(match[2]!);
      if (latitude != null &&
          longitude != null &&
          latitude.abs() <= 90 &&
          longitude.abs() <= 180 &&
          // "geo:0,0?q=…" is how a link says that it has only words.
          (latitude != 0 || longitude != 0)) {
        return MapPoint(latitude, longitude);
      }
    }
  }
  return null;
}

const _latitude = r'(-?\d{1,2}(?:\.\d{1,12})?)';
const _longitude = r'(-?\d{1,3}(?:\.\d{1,12})?)';

/// The most certain one first.
final _patterns = [
  // The place behind q or query is the one that is meant, and not the middle.
  RegExp('geo:[^?\\s]*\\?(?:[^\\s]*&)?q=$_latitude(?:,|%2C)$_longitude'),
  RegExp('geo:$_latitude,$_longitude'),
  RegExp('[?&]mlat=$_latitude&mlon=$_longitude'),
  RegExp('[?&](?:q|query|ll|destination)=$_latitude(?:,|%2C)$_longitude'),
  RegExp('!3d$_latitude!4d$_longitude'),
  RegExp('/@$_latitude,$_longitude'),
  RegExp('#map=\\d{1,2}(?:\\.\\d+)?/$_latitude/$_longitude'),
  // Two numbers with a point in them, and no others around them.
  RegExp(
    r'(?<![\d.,-])(-?\d{1,2}\.\d{3,12})\s*[,;\s]\s*(-?\d{1,3}\.\d{3,12})(?!\d|\.\d)',
  ),
];
