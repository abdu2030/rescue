import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/core/security/app_lock.dart';
import 'package:rescue/core/security/offline_authorisation.dart';
import 'package:rescue/features/account/account.dart';
import 'package:rescue/l10n/texts.dart';

import '../../support/account_page.dart';
import '../../support/english_texts.dart';
import '../../support/fake_account_server.dart';

void main() {
  late AccountOnPhone phone;
  late AccountController controller;
  setUp(() => phone = AccountOnPhone());

  Future<void> open(WidgetTester tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 2400);
    addTearDown(tester.view.reset);
    controller = await phone.open();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        localizationsDelegates: RescueLocalizations.localizationsDelegates,
        supportedLocales: RescueLocalizations.supportedLocales,
        home: AccountScreen(controller: controller),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder field(String label) => find.descendant(
    of: find.ancestor(
      of: find.text(label),
      matching: find.byType(MergeSemantics),
    ),
    matching: find.byType(TextField),
  );

  Future<void> fill(WidgetTester tester, Map<String, String> values) async {
    for (final MapEntry(key: label, value: text) in values.entries) {
      await tester.enterText(field(label), text);
    }
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  const credentials = {
    'E-mail address': FakeAccountServer.email,
    'Password': FakeAccountServer.password,
  };

  testWidgets('signs in with an invitation', (tester) async {
    phone.server.hasAccount = false;
    await open(tester);
    expect(find.text(englishTexts.accountGuest), findsOneWidget);
    expect(find.text(englishTexts.accountCode), findsNothing);

    await tap(tester, 'I have an invitation');
    await tap(tester, 'Use the invitation');
    expect(find.text(englishTexts.accountIncomplete), findsOneWidget);
    expect(phone.server.calls, isEmpty);

    await fill(tester, {
      'Invitation code': FakeAccountServer.invitation,
      ...credentials,
      'Name of this phone': 'Phone of Abeba',
    });
    await tap(tester, 'Use the invitation');

    expect(find.text('Fire brigade of Bole'), findsOneWidget);
    expect(find.text('Responder'), findsOneWidget);
    expect(find.text('Phone of Abeba'), findsOneWidget);
    expect(find.text('This phone'), findsOneWidget);
    // Whoever just typed the password need not unlock too.
    expect(phone.unlock.asked, 0);
  });

  testWidgets('hides the password until somebody wants to see it', (
    tester,
  ) async {
    await open(tester);
    bool isHidden() => tester.widget<TextField>(field('Password')).obscureText;
    expect(isHidden(), isTrue);
    await tester.tap(find.byTooltip('Show password'));
    await tester.pumpAndSettle();
    expect(isHidden(), isFalse);
    await tester.tap(find.byTooltip('Hide password'));
    await tester.pumpAndSettle();
    expect(isHidden(), isTrue);
  });

  testWidgets('says what is wrong, and keeps what was typed', (tester) async {
    await open(tester);
    await fill(tester, {...credentials, 'Password': 'something else'});
    await tap(tester, 'Sign in');
    expect(find.text(englishTexts.accountWrong), findsOneWidget);
    expect(find.text(FakeAccountServer.email), findsOneWidget);

    for (final (problem, title) in [
      (AccountProblem.noAnswer, englishTexts.accountNoAnswer),
      (AccountProblem.notBelieved, englishTexts.accountNotBelieved),
      (AccountProblem.wrongInvitation, englishTexts.accountWrongCode),
      (AccountProblem.weakPassword, englishTexts.accountWeakPassword),
      (AccountProblem.tooManyDevices, englishTexts.accountTooMany),
      (AccountProblem.refused, englishTexts.accountRefused),
      (AccountProblem.busy, englishTexts.accountBusy),
    ]) {
      phone.server.problems['signIn'] = [
        AccountException(
          problem,
          comeAgainAfter: const Duration(minutes: 14, seconds: 10),
        ),
      ];
      await tap(tester, 'Sign in');
      expect(find.text(title), findsOneWidget, reason: problem.name);
    }
    expect(find.text('Try again in 15 minutes.'), findsOneWidget);
  });

  testWidgets('goes on with the password when the invitation is used', (
    tester,
  ) async {
    phone.server
      ..hasAccount = false
      ..problems['challenge'] = [
        const AccountException(AccountProblem.noAnswer),
      ];
    await open(tester);
    await tap(tester, 'I have an invitation');
    await fill(tester, {
      'Invitation code': FakeAccountServer.invitation,
      ...credentials,
    });
    await tap(tester, 'Use the invitation');

    expect(find.text(englishTexts.accountReady), findsOneWidget);
    expect(find.text(englishTexts.accountCode), findsNothing);
    await tap(tester, 'Sign in');
    expect(find.text('Fire brigade of Bole'), findsOneWidget);
  });

  testWidgets('shows nothing before the phone is unlocked', (tester) async {
    await phone.signIn();
    phone.unlock.answer = UnlockResult.noScreenLock;
    await open(tester);
    void expectLocked() {
      for (final secret in [
        FakeAccountServer.email,
        'Fire brigade of Bole',
        'My phone',
      ]) {
        expect(find.text(secret), findsNothing);
      }
      expect(phone.server.calls, isNot(contains('phones')));
    }

    expect(find.text(englishTexts.accountLocked), findsOneWidget);
    expectLocked();
    await tap(tester, 'Unlock');
    expect(find.text(englishTexts.accountNoScreenLock), findsOneWidget);
    expectLocked();
    phone.unlock.answer = UnlockResult.refused;
    await tap(tester, 'Unlock');
    expect(find.text(englishTexts.accountNotUnlocked), findsOneWidget);
    expectLocked();

    phone.unlock.answer = UnlockResult.unlocked;
    await tap(tester, 'Unlock');
    expect(find.text(FakeAccountServer.email), findsOneWidget);

    // Five minutes away.
    controller.hideApp();
    phone.now = phone.now.add(const Duration(minutes: 5));
    controller.showApp();
    await tester.pumpAndSettle();
    expect(find.text(FakeAccountServer.email), findsNothing);
  });

  Future<void> openUnlocked(WidgetTester tester) async {
    await open(tester);
    await tap(tester, 'Unlock');
  }

  testWidgets('blocks a lost phone after the password', (tester) async {
    await phone.signIn();
    phone.server
      ..addPhone('dev_old', 'Old phone')
      ..addPhone('dev_gone', 'Gone phone', state: PhoneState.revoked)
      ..isPasswordFresh = false;
    await openUnlocked(tester);
    // Neither this phone nor one that is blocked already.
    expect(find.textContaining('Block “'), findsOneWidget);

    await tap(tester, 'Block “Old phone”');
    await tap(tester, 'Do not block it');
    expect(phone.server.calls, isNot(contains('block')));

    await tap(tester, 'Block “Old phone”');
    await tap(tester, 'Yes, I lost it');
    expect(find.text(englishTexts.accountPasswordAgain), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'wrong');
    await tap(tester, 'Block it');
    expect(find.text(englishTexts.accountWrong), findsOneWidget);
    expect(phone.server.phonesById['dev_old']!.state, PhoneState.active);

    await tap(tester, 'Block “Old phone”');
    await tap(tester, 'Yes, I lost it');
    await tester.enterText(find.byType(TextField), FakeAccountServer.password);
    await tap(tester, 'Block it');
    expect(find.text('“Old phone” is blocked'), findsOneWidget);
    expect(phone.server.phonesById['dev_old']!.state, PhoneState.revoked);
    expect(find.textContaining('Block “'), findsNothing);
    expect(find.text(englishTexts.accountWrong), findsNothing);
  });

  testWidgets('says that this phone was blocked', (tester) async {
    await phone.signIn();
    phone.server.blockElsewhere(await phone.id);
    await openUnlocked(tester);

    expect(find.text(englishTexts.accountBlockedTitle), findsOneWidget);
    expect(find.text(FakeAccountServer.email), findsNothing);
    expect(find.text(englishTexts.accountSignIn), findsOneWidget);
  });

  testWidgets('goes on without internet until the time is over', (
    tester,
  ) async {
    await phone.signIn();
    final start = phone.now;
    for (final (days, title) in [
      (0, englishTexts.offlineActive),
      (2, englishTexts.offlineGrace),
      (4, englishTexts.offlineExpired),
    ]) {
      phone.now = start.add(Duration(days: days));
      const away = AccountException(AccountProblem.noAnswer);
      phone.server.problems
        ..['authorisation'] = [away]
        ..['phones'] = [away];
      await openUnlocked(tester);
      expect(find.text(title), findsOneWidget);
      expect(find.text(englishTexts.accountPhonesMissing), findsOneWidget);
      expect(find.text('Fire brigade of Bole'), findsOneWidget);
    }
  });

  testWidgets('wants the password again when the session ended', (
    tester,
  ) async {
    await phone.signIn();
    phone.server.endSessions();
    await openUnlocked(tester);
    // What it was allowed stays.
    expect(find.text('Fire brigade of Bole'), findsOneWidget);
    expect(find.text('Sign in again'), findsOneWidget);
    expect(find.text('E-mail address'), findsNothing);

    await fill(tester, {'Password': FakeAccountServer.password});
    await tap(tester, 'Sign in');
    expect(find.text('Sign in again'), findsNothing);
    expect(find.text('My phone'), findsOneWidget);
  });

  testWidgets('signs out, also without internet', (tester) async {
    await phone.signIn();
    await openUnlocked(tester);
    await tap(tester, 'Sign out');
    await tap(tester, 'Stay signed in');
    expect(find.text(FakeAccountServer.email), findsOneWidget);

    phone.server.problems['signOut'] = [
      const AccountException(AccountProblem.noAnswer),
    ];
    await tap(tester, 'Sign out');
    await tap(tester, 'Sign out');
    expect(find.text(englishTexts.accountSignedOutAlone), findsOneWidget);
    expect(phone.store.values, isEmpty);
  });

  testWidgets('asks at once when the clock was ahead and is right again', (
    tester,
  ) async {
    await phone.signIn();
    final right = phone.now;
    phone.now = right.add(const Duration(days: 5));
    await (await phone.keeper()).load();
    phone.now = right.add(const Duration(minutes: 20));
    await open(tester);
    expect(phone.server.calls, contains('authorisation'));
    expect(controller.status, OfflineAuthorisationStatus.active);
  });

  testWidgets('asks the server at most once an hour by itself', (tester) async {
    await phone.signIn();
    await open(tester);
    int asked() =>
        phone.server.calls.where((call) => call == 'authorisation').length;
    Future<void> comeBackAfter(Duration time) async {
      controller.hideApp();
      phone.now = phone.now.add(time);
      controller.showApp();
      await tester.pumpAndSettle();
    }

    await comeBackAfter(const Duration(minutes: 59));
    expect(asked(), 0);
    await comeBackAfter(const Duration(minutes: 1));
    expect(asked(), 1);
    phone.server.problems['authorisation'] = [
      const AccountException(AccountProblem.noAnswer),
    ];
    await comeBackAfter(const Duration(hours: 1));
    await comeBackAfter(const Duration(minutes: 1));
    expect(asked(), 2);
  });
}
