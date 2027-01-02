import 'texts.dart';

/// Rounded as people say it: "40 m", "1.2 km", "14 km". With [roundsUp] it is
/// never less than it is.
String distanceText(
  RescueLocalizations texts,
  double meters, {
  bool roundsUp = false,
}) {
  int round(double value) => roundsUp ? value.ceil() : value.round();
  final tens = meters < 100 ? round(meters) : round(meters / 10) * 10;
  if (tens < 1000) return texts.distanceMeters(tens);
  final tenths = round(meters / 100) / 10;
  return texts.distanceKilometers(
    tenths < 10 ? tenths : round(meters / 1000).toDouble(),
  );
}
