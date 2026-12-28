import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

/// Words that a screen reader finds on a whole area and not in their own place.
///
/// Text that forms no part of its own is given to the area around it. It is then
/// read before everything in that area, also when it stands at the end.
List<String> looseWords(WidgetTester tester) {
  final loose = <String>[];

  /// Whether [node] or anything in it has words.
  bool visit(SemanticsNode node) {
    final data = node.getSemanticsData();
    final hasWords = data.label.isNotEmpty;
    // A sign and its word are meant to be one thing.
    if (node.mergeAllDescendantsIntoThisNode) return hasWords;

    var hasWordsInside = false;
    node.visitChildren((child) {
      if (visit(child)) hasWordsInside = true;
      return true;
    });
    // The name of a page or dialog is said when it opens.
    if (hasWords && hasWordsInside && !data.flagsCollection.namesRoute) {
      loose.add(data.label);
    }
    return hasWords || hasWordsInside;
  }

  for (final view in tester.binding.renderViews) {
    final root = view.owner?.semanticsOwner?.rootSemanticsNode;
    if (root != null) visit(root);
  }
  return loose;
}
