import 'package:flutter_test/flutter_test.dart';

import 'package:rescue/main.dart';

void main() {
  testWidgets('shows baseline app', (tester) async {
    await tester.pumpWidget(const RescueApp());

    expect(find.text('Rescue'), findsOneWidget);
  });
}
