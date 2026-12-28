import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/identifiers/short_code.dart';
import 'package:rescue/design_system/components/sos_key.dart';
import 'package:rescue/features/incident_reporting/incident_reporting.dart';

import 'guest_app.dart';
import 'loose_words.dart';
import 'moving_ink.dart';
import 'screen_walk.dart';

/// Everything a guest may open. A page that is missing here needs a decision: may
/// somebody without an account see it?
final guestPages = {
  'Help',
  'Reports',
  'Safety',
  'Emergency numbers',
  'SOS',
  'New report',
  'Report saved',
  'Code ${shortCodeFor('inc_sos')}',
  'Add information',
  'Menu',
  'What this phone keeps',
  'My reports',
  'Is this phone ready?',
  'Nearby phones',
  'Diagnostic report',
  'Secure unlock',
  'Authentication',
};

/// A report has so many questions that they are half of the walk. Two files, so
/// that both halves run at the same time.
const reportPages = {'New report', 'Report saved'};

/// The question before an SOS, and dialogs, have no title.
const withoutTitle = '';

const guestWalkTime = Timeout(Duration(minutes: 5));

/// A small phone, as most people have.
/// The letters of this test are about twice as wide as real ones, so the phone is
/// a little higher than a small one: the line at the top alone can need two lines
/// more. The pictures use real letters, and check a phone of 360 by 640.
const smallPhone = Size(360, 740);

/// For every test that walks through the app of a guest.
void setUpGuest() {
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
}

void usePhone(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = smallPhone;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

/// Presses every button and checks every page. The titles of the pages it saw.
Future<Set<String>> walkAsGuest(
  WidgetTester tester, {
  List<String> from = const [],
  required bool Function(String title) isOutside,
}) async {
  usePhone(tester);
  final pages = <String>{};
  await walkScreens(
    tester,
    start: guestApp,
    from: from,
    isOutside: isOutside,
    onScreen: (title, way) async {
      if (title != withoutTitle) pages.add(title);
      await expectGoodPage(tester, way);
    },
  );
  return pages;
}

/// The large field, or the key in the corner at the bottom.
void expectSosInReach(WidgetTester tester, String way) {
  // An SOS is already saved on its page, and on what that page opens.
  final sosPage = find.byType(SosScreen, skipOffstage: false);
  if (sosPage.evaluate().isNotEmpty) return;
  if (find.byType(SosField).evaluate().isNotEmpty) return;
  final key = find.byType(SosKey);
  expect(key, findsOneWidget, reason: way);
  // A person who uses the left hand has it in the other corner.
  final phone = tester.view.physicalSize;
  expect(
    phone.bottomRight(Offset.zero) == tester.getBottomRight(key) ||
        phone.bottomLeft(Offset.zero) == tester.getBottomLeft(key),
    isTrue,
    reason: way,
  );
  expect(tester.getSize(key).height, greaterThan(48));
}

/// Everything fits, can be pressed, read, and heard, also with double text.
Future<void> expectGoodPage(WidgetTester tester, String way) async {
  expectSosInReach(tester, way);
  for (final textScale in [2.0, 1.0]) {
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    await tester.pump();
    expect(tester.takeException(), isNull, reason: '$way, $textScale');

    expect(inkLeftBehind(), isEmpty, reason: '$way, $textScale');

    // High enough to see the whole page at once.
    tester.view.physicalSize = Size(smallPhone.width, 4000);
    final semantics = tester.ensureSemantics();
    await tester.pump();
    expect(looseWords(tester), isEmpty, reason: '$way, $textScale');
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
    tester.view.physicalSize = smallPhone;
  }
}
