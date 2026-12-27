import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/guest_app.dart';
import '../support/screen_walk.dart';

/// Everything a guest may open. A page that is missing here needs a decision: may
/// somebody without an account see it?
const _guestPages = {
  'Home',
  'Report',
  'Safety',
  'SOS',
  'Emergency report',
  'Report saved',
  'My reports',
  'Correct SOS',
  'Is this phone ready?',
  'Diagnostic report',
  'Secure unlock',
  'Authentication',
};

/// A small phone, as most people have.
const _smallPhone = Size(360, 640);

void main() {
  setUp(() {
    // The account page opens the storage and the lock of the phone itself.
    FlutterSecureStorage.setMockInitialValues({});
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/local_auth'),
          (call) async => false,
        );
  });

  void usePhone(WidgetTester tester) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = _smallPhone;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  testWidgets(
    'a guest can use every page, also with double text, and no other page',
    (tester) async {
      usePhone(tester);
      final pages = <String>{};

      await walkScreens(
        tester,
        start: guestApp,
        onScreen: (title, way) async {
          pages.add(title);
          for (final textScale in [2.0, 1.0]) {
            tester.platformDispatcher.textScaleFactorTestValue = textScale;
            await tester.pump();
            expect(tester.takeException(), isNull, reason: '$way, $textScale');

            // High enough to see the whole page at once.
            tester.view.physicalSize = Size(_smallPhone.width, 4000);
            final semantics = tester.ensureSemantics();
            await tester.pump();
            for (final guideline in [
              androidTapTargetGuideline,
              labeledTapTargetGuideline,
              const MinimumTextContrastGuidelineAAA(),
            ]) {
              await expectLater(
                tester,
                meetsGuideline(guideline),
                reason: '$way, $textScale',
              );
            }
            semantics.dispose();
            tester.view.physicalSize = _smallPhone;
          }
        },
      );

      expect(pages, _guestPages);
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  testWidgets('one thumb reaches the SOS button at every text size', (
    tester,
  ) async {
    usePhone(tester);
    await tester.pumpWidget(guestApp());
    for (final textScale in [1.0, 1.3, 2.0]) {
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      await tester.pumpAndSettle();

      final button = tester.getRect(
        find.widgetWithText(FilledButton, 'Save SOS now'),
      );
      expect(button.top, greaterThan(_smallPhone.height / 2));
      expect(button.height, greaterThanOrEqualTo(48));
      expect(
        button.bottom,
        lessThanOrEqualTo(tester.getTopLeft(find.byType(NavigationBar)).dy),
      );
    }
  });
}
