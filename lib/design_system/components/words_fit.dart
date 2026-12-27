import 'package:material_ui/material_ui.dart';

/// True when no word is longer than [width], so that none breaks. Words in
/// Amharic can be much longer than in English.
bool wordsFit(
  BuildContext context,
  Iterable<String> texts,
  double width,
  TextStyle? style,
) => texts.every((text) {
  final words = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  )..layout();
  final longest = words.minIntrinsicWidth;
  words.dispose();
  return longest <= width;
});

/// From here on, things stand below each other instead of next to each other.
bool isLargeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(10) > 13;
