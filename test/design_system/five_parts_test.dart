import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/app/theme/rescue_theme.dart';
import 'package:rescue/design_system/components/fact_strip.dart';
import 'package:rescue/design_system/components/relay_line.dart';
import 'package:rescue/design_system/components/sign_row.dart';
import 'package:rescue/design_system/components/sos_key.dart';
import 'package:rescue/design_system/tokens/rescue_icons.dart';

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
    var presses = 0;
    await show(tester, SosKey('SOS', onPressed: () => presses++), textScale: 2);
    await tester.tap(find.byType(SosKey));
    expect(tester.getSize(find.byType(SosKey)).width, SosKey.width);
    expect(
      tester.getSemantics(find.text('SOS')),
      isSemantics(label: 'SOS', isButton: true, hasTapAction: true),
    );

    await show(
      tester,
      SosField(
        label: 'SOS',
        action: 'Save SOS now',
        note: 'It is saved on this phone first.',
        onPressed: () => presses++,
      ),
      textScale: 2,
    );
    await tester.tap(find.text('Save SOS now'));
    expect(presses, 2);
    expect(
      tester.getSemantics(find.text('Save SOS now')).label,
      'SOS\nSave SOS now\nIt is saved on this phone first.',
    );
    semantics.dispose();
  });
}
