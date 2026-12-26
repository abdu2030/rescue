import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/app/theme/rescue_theme.dart';
import 'package:rescue/features/delivery_tracking/presentation/widgets/delivery_status_timeline.dart';

void main() {
  testWidgets('delivery timeline avoids false authority acknowledgement', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: RescueTheme.light(),
        home: const Scaffold(body: DeliveryStatusTimeline()),
      ),
    );

    expect(find.text('Saved securely on this phone'), findsOneWidget);
    expect(find.text('Shared with a nearby RescueMesh device'), findsOneWidget);
    expect(find.text('This is not authority acknowledgement.'), findsOneWidget);
    expect(find.text('Sent'), findsNothing);
    expect(find.text('Delivered'), findsNothing);
  });
}
