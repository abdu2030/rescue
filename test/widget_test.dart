import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/app/app.dart';

void main() {
  testWidgets('shows RescueMesh emergency home', (tester) async {
    await tester.pumpWidget(const RescueMeshApp());
    await tester.pumpAndSettle();

    expect(find.text('RescueMesh controlled exercise'), findsOneWidget);
    expect(find.text('Report an emergency'), findsOneWidget);
    expect(find.text('Internet offline'), findsOneWidget);
    expect(find.text('Mesh searching'), findsOneWidget);
    expect(find.text('Sync queued'), findsOneWidget);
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
