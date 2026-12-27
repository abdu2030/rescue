import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rescue/app/app.dart';
import 'package:rescue/app/config/app_environment.dart';
import 'package:rescue/app/router/user_role.dart';
import 'package:rescue/design_system/components/sos_key.dart';
import 'package:rescue/features/incident_reporting/incident_reporting.dart';

import '../support/english_texts.dart';
import '../support/guest_app.dart';
import '../support/screen_walk.dart';

/// Everything a guest may open. A page that is missing here needs a decision: may
/// somebody without an account see it?
const _guestPages = {
  'Help',
  'Reports',
  'Safety',
  'Emergency numbers',
  'SOS',
  'Emergency report',
  'Report saved',
  'Correct SOS',
  'Is this phone ready?',
  'Diagnostic report',
  'Secure unlock',
  'Authentication',
};

/// The question before an SOS, and dialogs, have no title.
const _withoutTitle = '';

/// A small phone, as most people have.
/// The letters of this test are about twice as wide as real ones, so the phone is
/// a little higher than a small one. The pictures use real letters.
const _smallPhone = Size(360, 680);

void main() {
  setUpAll(() => WidgetController.hitTestWarningShouldBeFatal = true);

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

  /// The large field, or the key in the corner at the bottom.
  void expectSosInReach(WidgetTester tester, String way) {
    // An SOS is already saved on its page, and on what that page opens.
    final sosPage = find.byType(SosScreen, skipOffstage: false);
    if (sosPage.evaluate().isNotEmpty) return;
    if (find.byType(SosField).evaluate().isNotEmpty) return;
    expect(find.byType(SosKey), findsOneWidget, reason: way);
    expect(
      tester.getBottomRight(find.byType(SosKey)),
      tester.view.physicalSize.bottomRight(Offset.zero),
      reason: way,
    );
    expect(tester.getSize(find.byType(SosKey)).height, greaterThan(48));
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
          if (title != _withoutTitle) pages.add(title);
          expectSosInReach(tester, way);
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
      if (role == UserRole.guest) continue;
      await tester.tap(find.byTooltip('More'));
      await tester.pumpAndSettle();
      expect(find.text('Settings and privacy'), findsOneWidget);
      expectSosInReach(tester, '${role.name} more');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Settings and privacy'), findsNothing);
    }
  });
}
