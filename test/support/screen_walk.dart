import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/features/incident_reporting/incident_reporting.dart';

/// Presses everything that can be pressed, on every screen that can be reached.
///
/// [start] shows the app from the beginning. [onScreen] is called once for each
/// screen, with its title and the buttons that lead to it.
Future<void> walkScreens(
  WidgetTester tester, {
  required Widget Function() start,
  required Future<void> Function(String title, String way) onScreen,
}) async {
  Future<void> press(int index) async {
    final button = _buttons()[index];
    await Scrollable.ensureVisible(button, alignment: 0.5);
    await tester.pump();
    await tester.tapAt(tester.getCenter(find.byWidget(button.widget)));
    await _pumpPage(tester);
  }

  Future<void> show(List<int> steps) async {
    await tester.pumpWidget(start());
    await _pumpPage(tester);
    for (final step in steps) {
      await press(step);
    }
  }

  final seen = <String>{};
  // Buttons that leave the screen as it is, such as switches.
  final pointless = <String>{};
  final open = <({List<int> steps, String way})>[];

  Future<void> look(List<int> steps, String way) async {
    // The same buttons in another number are not another screen.
    if (!seen.add('${_title()}: ${_labels().toSet()}')) return;
    await onScreen(_title(), way);
    open.add((steps: steps, way: way));
  }

  await show(const []);
  await look(const [], 'Start');
  // The shortest way to a screen comes first.
  while (open.isNotEmpty) {
    final (:steps, :way) = open.removeAt(0);
    await show(steps);
    final title = _title();
    final labels = _labels();
    bool isBack() => _title() == title && listEquals(_labels(), labels);

    for (final (index, label) in labels.indexed) {
      if (labels.indexOf(label) != index) continue;
      if (pointless.contains('$title: $label')) continue;
      if (!isBack()) await show(steps);
      await press(index);
      if (isBack()) {
        pointless.add('$title: $label');
        continue;
      }
      await look([...steps, index], '$way > $label');
      await tester.binding.handlePopRoute();
      await _pumpPage(tester);
    }
  }
}

/// Long enough for a page to open. Waiting until nothing moves would never end
/// on a page that shows progress.
Future<void> _pumpPage(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

List<Element> _buttons() => find
    .byWidgetPredicate(
      (widget) => widget is InkResponse && widget.onTap != null,
    )
    .evaluate()
    .where(_isOnTop)
    .toList();

/// False for a page below a question or a sheet. Pages can be inside pages.
bool _isOnTop(Element element) {
  var route = ModalRoute.of(element);
  while (route != null) {
    if (!route.isCurrent) return false;
    route = ModalRoute.of(route.navigator!.context);
  }
  return true;
}

List<String> _labels() => _buttons().map(_labelOf).toList();

/// The title of the page, or the name of the place in the bar at the bottom.
String _title() {
  final titles = find
      .descendant(
        of: find.byWidgetPredicate((widget) => widget is AppBar),
        matching: find.byType(Text),
      )
      .evaluate()
      .where(_isOnTop);
  if (titles.isNotEmpty) return (titles.first.widget as Text).data ?? '';
  if (find.byType(SosScreen).evaluate().where(_isOnTop).isNotEmpty) {
    return 'SOS';
  }

  final bars = find.byType(NavigationBar).evaluate().where(_isOnTop);
  if (bars.isEmpty) return '';
  final bar = bars.single.widget as NavigationBar;
  return (bar.destinations[bar.selectedIndex] as NavigationDestination).label;
}

/// Without numbers, which change with the time.
String _labelOf(Element element) {
  String? label;
  void visit(Element child) {
    if (label != null) return;
    if (child.widget case Text(:final data?)) {
      label = data;
    } else {
      child.visitChildElements(visit);
    }
  }

  element.visitChildElements(visit);
  return (label ??
          element.findAncestorWidgetOfExactType<Tooltip>()?.message ??
          '${element.widget.runtimeType}')
      .replaceAll(RegExp('[0-9]+'), '#');
}
