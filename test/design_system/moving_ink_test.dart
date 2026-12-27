import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/app/theme/rescue_theme.dart';
import 'package:rescue/design_system/components/choices.dart';
import 'package:rescue/design_system/components/page_scaffold.dart';
import 'package:rescue/design_system/components/sign_row.dart';
import 'package:rescue/design_system/tokens/rescue_icons.dart';

import '../support/moving_ink.dart';

void main() {
  final row = SignRow(icon: RescueIcons.info, title: 'Row', onTap: () {});
  final grid = SignGrid([
    Choice('Fire', icon: RescueIcons.fire, isSelected: true, onTap: () {}),
  ]);

  Future<void> show(WidgetTester tester, Widget page) => tester.pumpWidget(
    MaterialApp(
      theme: RescueTheme.light(),
      home: Scaffold(body: page),
    ),
  );

  testWidgets('a page moves its lines together with its words', (tester) async {
    await show(tester, RescuePageScaffold(band: grid, children: [row]));
    expect(find.byType(Ink), findsWidgets);
    expect(inkLeftBehind(), isEmpty);
  });

  testWidgets('the check finds a line that stays behind', (tester) async {
    await show(tester, ListView(children: [row]));
    expect(inkLeftBehind(), isNotEmpty);
  });
}
