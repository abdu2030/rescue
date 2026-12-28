import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/design_system/components/info_band.dart';

import '../support/guest_app.dart';
import '../support/guest_walk.dart';

/// What a person hears who cannot see the screen.
void main() {
  setUpGuest();

  List<String> readOut(WidgetTester tester) => [
    for (final node in tester.semantics.simulatedAccessibilityTraversal())
      node.getSemanticsData().label,
  ];

  testWidgets('SOS is the first thing on every start page', (tester) async {
    usePhone(tester);
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(guestApp());
    for (final place in ['Help', 'Reports', 'Safety']) {
      await tester.tap(find.widgetWithText(NavigationDestination, place));
      await tester.pumpAndSettle();
      final words = readOut(tester);
      expect(words.first.split('\n').first, 'SOS', reason: place);
      expect(words.last, contains('Safety'), reason: place);
    }
    semantics.dispose();
  });

  testWidgets('two activations of the first thing save an SOS', (tester) async {
    usePhone(tester);
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(guestApp());
    await tester.pumpAndSettle();

    void activateFirst() => tester.semantics.performAction(
      find.semantics.byLabel(readOut(tester).first),
      SemanticsAction.tap,
    );
    activateFirst();
    await tester.pump();
    expect(readOut(tester).first, contains('Tap again to save SOS'));
    activateFirst();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    // The seconds must not be said again and again, so they are outside of the
    // part that speaks by itself.
    final before = readOut(tester);
    expect(before.first, 'Practice version\nSOS saved on this phone');
    expect(before[1], contains('seconds'));
    await tester.pump(const Duration(seconds: 1));
    final after = readOut(tester);
    expect(after.first, before.first);
    expect(after[1], isNot(before[1]));
    expect(
      tester.getSemantics(find.text('SOS saved on this phone')),
      isSemantics(isLiveRegion: true),
    );
    expect(
      tester.getSemantics(find.textContaining('seconds')),
      isSemantics(isLiveRegion: false),
    );

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 20));
    semantics.dispose();
  });

  testWidgets('two messages below each other are read one by one', (
    tester,
  ) async {
    usePhone(tester);
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(guestApp());
    await tester.tap(find.widgetWithText(NavigationDestination, 'Safety'));
    await tester.pumpAndSettle();
    expect(find.byType(InfoBand), findsNWidgets(2));
    expect(
      readOut(tester).where((words) => words.startsWith('Flood water\n')),
      hasLength(1),
    );
    semantics.dispose();
  });
}
