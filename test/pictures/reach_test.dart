import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/app/app.dart';
import 'package:rescue/app/config/app_environment.dart';
import 'package:rescue/app/router/user_role.dart';
import 'package:rescue/design_system/components/sos_key.dart';
import 'package:rescue_mesh_transport/mesh_transport.dart';

import '../support/english_texts.dart';
import '../support/fake_mesh_transport.dart';
import '../support/guest_app.dart';
import '../support/screen_picture.dart';

/// Needs the real letters of the app, so it is in this folder. It stores no
/// pictures.
void main() {
  const smallPhone = Size(360, 640);

  void usePhone(WidgetTester tester) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = smallPhone;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  testWidgets('one thumb reaches the SOS field at every text size', (
    tester,
  ) async {
    usePhone(tester);
    // The longest line at the top that is usual: it also names phones nearby.
    await tester.pumpWidget(
      guestApp(transport: FakeMeshTransport(state: TransportState.ready)),
    );
    for (final textScale in [1.0, 1.3, 2.0]) {
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.textContaining('No phones nearby.'), findsOneWidget);
      expect(cutOffTexts(), isEmpty, reason: '$textScale');

      final field = tester.getRect(find.byType(SosField));
      expect(field.top, greaterThan(smallPhone.height / 2));
      expect(field.height, greaterThanOrEqualTo(128));
      expect(
        field.bottom,
        lessThanOrEqualTo(tester.getTopLeft(find.byType(NavigationBar)).dy),
      );
    }
  });

  testWidgets('the places of every role fit next to the SOS key', (
    tester,
  ) async {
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
      tester.platformDispatcher.textScaleFactorTestValue = 1;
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
      await tester.tap(find.byType(NavigationDestination).last);

      for (final textScale in [1.0, 2.0]) {
        tester.platformDispatcher.textScaleFactorTestValue = textScale;
        await tester.pumpAndSettle();
        expect(cutOffTexts(), isEmpty, reason: '${role.name}, $textScale');
        expect(tester.takeException(), isNull);
      }
    }
  });
}
