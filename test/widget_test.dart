import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/app/app.dart';

void main() {
  testWidgets('shows guest emergency home without protected tabs', (
    tester,
  ) async {
    await tester.pumpWidget(const RescueMeshApp());
    await tester.pumpAndSettle();

    expect(find.text('Emergency help'), findsOneWidget);
    expect(find.text('Save SOS now'), findsOneWidget);
    expect(find.text('Report an emergency'), findsOneWidget);
    expect(find.text('Internet offline'), findsOneWidget);
    expect(find.text('Mesh searching'), findsOneWidget);
    expect(find.text('Sync queued'), findsOneWidget);
    expect(find.text('Home'), findsWidgets);
    expect(find.text('Report'), findsWidgets);
    expect(find.text('Safety'), findsWidgets);
    expect(find.text('Assignments'), findsNothing);
    expect(find.text('Field map'), findsNothing);
    expect(find.text('Teams'), findsNothing);
  });

  testWidgets('saves one tap guest SOS offline', (tester) async {
    await tester.pumpWidget(const RescueMeshApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save SOS now'));
    await tester.pumpAndSettle();

    expect(find.text('SOS saved'), findsOneWidget);
    expect(find.text('Guest SOS saved on this phone'), findsOneWidget);
    expect(find.text('Waiting for delivery route'), findsOneWidget);
    expect(find.text('Minimal guest report'), findsOneWidget);
    expect(find.text('Emergency SOS'), findsOneWidget);
    expect(find.text('Guest reporter'), findsOneWidget);
  });

  testWidgets('opens emergency report flow', (tester) async {
    await tester.pumpWidget(const RescueMeshApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Report an emergency'));
    await tester.pumpAndSettle();

    expect(find.text('Emergency report'), findsOneWidget);
    expect(find.text('Select the emergency'), findsOneWidget);
  });
}
