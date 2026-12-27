import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Lines and grounds that stay where they are while their words are scrolled.
///
/// The next [Material] above an [Ink] or an [InkWell] draws it. That one must
/// move together with the words, so it must be inside of what scrolls. See
/// `MovingInk`.
List<Element> inkLeftBehind() => [
  for (final ink
      in find
          .byWidgetPredicate((widget) => widget is Ink || widget is InkResponse)
          .evaluate())
    if (!_movesWithItsWords(ink)) ink,
];

bool _movesWithItsWords(Element ink) {
  var moves = true;
  ink.visitAncestorElements((ancestor) {
    if (ancestor.widget is Material) return false;
    if (ancestor.widget is Scrollable) moves = false;
    return moves;
  });
  return moves;
}
