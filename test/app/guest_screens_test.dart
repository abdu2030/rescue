import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/app/app.dart';
import 'package:rescue/app/config/app_environment.dart';
import 'package:rescue/app/router/user_role.dart';

import '../support/english_texts.dart';
import '../support/guest_app.dart';
import '../support/guest_walk.dart';

void main() {
  setUpGuest();

  testWidgets(
    'a guest can use every page, also with double text, and no other page',
    (tester) async {
      final pages = await walkAsGuest(
        tester,
        // The other half of the walk, see guest_report_test.dart.
        isOutside: reportPages.contains,
      );
      expect(pages, guestPages.difference({'Report saved'}));
    },
    timeout: guestWalkTime,
  );

  testWidgets('every role has the SOS key in the same corner', (tester) async {
    usePhone(tester);
    await tester.pumpWidget(
      RescueMeshApp(
        config: AppEnvironmentConfig(
          environment: AppEnvironment.development,
          apiBaseUri: Uri.parse('https://example.invalid'),
        ),
        services: guestServices(),
      ),
    );
    for (final role in UserRole.values) {
      await tester.pumpAndSettle();
      // Everybody starts as a guest.
      if (role != UserRole.guest) {
        await tester.tap(find.byTooltip('Change role'));
        await tester.pumpAndSettle();
        final choice = find.widgetWithText(
          RadioListTile<UserRole>,
          role.label(englishTexts),
        );
        await tester.ensureVisible(choice);
        await tester.tap(choice);
        await tester.pumpAndSettle();
      }

      final places = find.byType(NavigationDestination);
      for (var i = 0; i < places.evaluate().length; i++) {
        await tester.tap(places.at(i));
        await tester.pumpAndSettle();
        expectSosInReach(tester, '${role.name} $i');
        expect(tester.takeException(), isNull);
      }
      await tester.tap(find.byTooltip('Menu'));
      await tester.pumpAndSettle();
      expect(find.text('Language'), findsOneWidget);
      expectSosInReach(tester, '${role.name} menu');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Language'), findsNothing);
    }
  });
}
