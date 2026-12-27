import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/app/theme/rescue_theme.dart';
import 'package:rescue/design_system/components/fact_strip.dart';
import 'package:rescue/design_system/components/relay_line.dart';
import 'package:rescue/design_system/components/sign_row.dart';
import 'package:rescue/design_system/components/sos_key.dart';
import 'package:rescue/design_system/tokens/rescue_icons.dart';

import '../support/sos_presses.dart';

void main() {
  Future<void> show(WidgetTester tester, Widget part, {double textScale = 1}) {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    return tester.pumpWidget(
      MaterialApp(
        theme: RescueTheme.light(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(body: SingleChildScrollView(child: part)),
      ),
    );
  }

  testWidgets('relay line: each step is read out as one', (tester) async {
    final semantics = tester.ensureSemantics();
    await show(
      tester,
      const RelayLine([
        RelayStep(
          title: 'This phone',
          details: ['Saved'],
          time: '14:18',
          isProven: true,
        ),
        RelayStep(
          title: 'Phones nearby',
          details: ['Not yet'],
          isProven: false,
        ),
      ]),
    );
    // Somebody who cannot see the dashes hears the same.
    expect(
      tester.getSemantics(find.text('This phone')).label,
      'This phone\nSaved\n14:18',
    );
    expect(
      tester.getSemantics(find.text('Phones nearby')).label,
      'Phones nearby\nNot yet',
    );
    semantics.dispose();
  });

  testWidgets('fact strip: a code is read out letter by letter', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    const facts = FactStrip([
      Fact.code('K7M-4QX', 'say this code'),
      Fact('41 %', 'battery'),
    ]);
    await show(tester, facts);
    expect(
      tester.getSemantics(find.text('K7M-4QX')).label,
      'K 7 M 4 Q X\nsay this code',
    );
    expect(
      tester.getTopLeft(find.text('41 %')).dy,
      tester.getTopLeft(find.text('K7M-4QX')).dy,
    );

    // With large text there is no room next to each other.
    await show(tester, facts, textScale: 2);
    expect(
      tester.getTopLeft(find.text('41 %')).dy,
      greaterThan(tester.getBottomLeft(find.text('K7M-4QX')).dy),
    );
    semantics.dispose();
  });

  testWidgets('sign row: the button below it stays a button of its own', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var fixed = 0;
    await show(
      tester,
      SignRow(
        icon: RescueIcons.problem,
        title: 'Is there enough battery?',
        details: const ['No', '9 %.'],
        action: OutlinedButton(
          onPressed: () => fixed++,
          child: const Text('Open battery saver'),
        ),
      ),
    );
    expect(
      tester.getSemantics(find.text('Is there enough battery?')).label,
      'Is there enough battery?\nNo\n9 %.',
    );
    await tester.tap(find.text('Open battery saver'));
    expect(fixed, 1);
    // An arrow would promise that the row itself can be pressed.
    expect(find.byIcon(RescueIcons.next), findsNothing);
    semantics.dispose();
  });

  testWidgets('SOS key and field: one large button each', (tester) async {
    final semantics = tester.ensureSemantics();
    var saved = 0;
    var taps = 0;
    await show(
      tester,
      SosKey(testSosWords, onTap: () => taps++, onSos: () => saved++),
      textScale: 2,
    );
    await tester.tap(find.byType(SosKey));
    expect((taps, saved), (1, 0));
    expect(tester.getSize(find.byType(SosKey)).width, SosKey.width);
    expect(
      tester.getSemantics(find.text('SOS')),
      isSemantics(
        label: 'SOS',
        isButton: true,
        hasTapAction: true,
        hasLongPressAction: true,
        onTapHint: 'tap hint',
        onLongPressHint: 'hold hint',
      ),
    );

    await show(
      tester,
      SosField(testSosWords, onSos: () => saved++),
      textScale: 2,
    );
    expect(
      tester.getSemantics(find.text('Press and hold')).label,
      'SOS\nPress and hold\nIt is saved on this phone first.',
    );
    semantics.dispose();
  });

  group('SOS field', () {
    var saved = 0;
    setUp(() => saved = 0);
    Future<void> showField(WidgetTester tester, {bool needsSecondTap = true}) =>
        show(
          tester,
          SosField(
            testSosWords,
            onSos: () => saved++,
            needsSecondTap: needsSecondTap,
          ),
        );
    final field = find.byType(SosField);

    testWidgets('a screen reader saves with two taps or one long press', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await showField(tester);
      String words() => tester.getSemantics(find.text('SOS')).label;

      tester.semantics.tap(find.semantics.byLabel(RegExp('SOS')));
      await tester.pump();
      expect(saved, 0);
      expect(words(), contains('Tap again to save SOS'));
      expect(
        tester.getSemantics(find.text('SOS')),
        isSemantics(isLiveRegion: true),
      );
      tester.semantics.tap(find.semantics.byLabel(RegExp('SOS')));
      await tester.pump();
      expect(saved, 1);

      tester.semantics.longPress(find.semantics.byLabel(RegExp('SOS')));
      expect(saved, 2);
      semantics.dispose();
    });

    testWidgets('forgets a single tap', (tester) async {
      await showField(tester);
      await tester.tap(field);
      await tester.pump(sosSecondTapTime);
      expect(find.text('Press and hold'), findsOneWidget);
      await tester.tap(field);
      expect(saved, 0);
      await tester.pump(sosSecondTapTime);
    });

    testWidgets('needs one tap after a tap on the key', (tester) async {
      await showField(tester, needsSecondTap: false);
      await tester.tap(field);
      expect(saved, 1);
    });

    testWidgets('a finger that leaves the field saves nothing', (tester) async {
      await showField(tester);
      final finger = await tester.startGesture(tester.getCenter(field));
      await tester.pump(const Duration(milliseconds: 600));
      await finger.moveTo(tester.getBottomLeft(field) + const Offset(20, 40));
      await tester.pump(sosHoldTime);
      await finger.up();
      await tester.pump(sosHoldTime);
      expect(saved, 0);
    });

    testWidgets('a trembling finger and a second finger change nothing', (
      tester,
    ) async {
      await showField(tester);
      final finger = await tester.startGesture(tester.getCenter(field));
      final other = await tester.startGesture(
        tester.getTopLeft(field) + const Offset(5, 5),
      );
      await tester.pump();
      for (var i = 0; i < 14; i++) {
        await finger.moveBy(Offset(0, i.isEven ? 30 : -30));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await other.up();
      expect(saved, 0);
      await tester.pump(const Duration(milliseconds: 116));
      expect(saved, 1);
      await finger.up();
      await tester.pump(sosHoldTime);
      expect(saved, 1);
    });

    testWidgets('needs the whole time on a phone without animations', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await showField(tester);
      await holdSos(
        tester,
        field,
        time: sosHoldTime - const Duration(milliseconds: 50),
      );
      expect(saved, 0);
      await tester.pump(sosSecondTapTime);
      await holdSos(tester, field);
      expect(saved, 1);
    });
  });
}
