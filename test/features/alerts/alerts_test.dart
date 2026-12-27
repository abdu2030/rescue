import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/design_system/components/alert_band.dart';
import 'package:rescue/design_system/components/sign_row.dart';
import 'package:rescue/design_system/tokens/rescue_tone.dart';
import 'package:rescue/features/alerts/alerts.dart';
import 'package:rescue/l10n/texts.dart';

import '../../support/public_alerts.dart';

void main() {
  final now = DateTime(2026, 8, 7, 14, 17);
  late int maps;

  Future<void> openList(WidgetTester tester, List<PublicAlert> alerts) async {
    maps = 0;
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        // A new app each time, not the page that is still open.
        key: UniqueKey(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!,
        ),
        localizationsDelegates: RescueLocalizations.localizationsDelegates,
        home: Scaffold(
          body: AlertsScreen(
            alerts: alerts,
            onMap: () => maps++,
            clock: () => now,
          ),
        ),
      ),
    );
  }

  Future<AlertBand> openAlert(WidgetTester tester, PublicAlert alert) async {
    await openList(tester, [alert]);
    await tester.tap(find.text(alert.title));
    await tester.pumpAndSettle();
    return tester.widget<AlertBand>(find.byType(AlertBand));
  }

  testWidgets('only a checked signature makes an alert look official', (
    tester,
  ) async {
    final band = await openAlert(tester, floodAlert(now));
    expect(band.mark, 'Official. Signature checked.');
    expect(band.tone, RescueTone.warning);
    expect(band.hasStripes, isTrue);

    for (final (fake, mark) in [
      // Somebody writes "official" into a message.
      (
        floodAlert(now, isSignatureChecked: false),
        'Says it is official. Signature not checked.',
      ),
      (
        floodAlert(now, source: AlertSource.organisation),
        'From an organisation. Signature checked.',
      ),
      (
        floodAlert(now, source: AlertSource.person, isSignatureChecked: false),
        'Passed on by a person. Signature not checked.',
      ),
      (floodAlert(now, isExample: true), 'Example, not a real alert'),
    ]) {
      final band = await openAlert(tester, fake);
      expect(band.mark, mark);
      expect(band.tone, isNot(RescueTone.warning), reason: mark);
      expect(band.hasStripes, isFalse, reason: mark);
    }
  });

  testWidgets('an alert that is over is never shown as active', (tester) async {
    final replaced = floodAlert(
      now,
      title: 'Old warning',
      replacedAt: now.subtract(const Duration(minutes: 22)),
    );
    final ended = floodAlert(
      now,
      title: 'Ended warning',
      endsAt: now.subtract(const Duration(hours: 1)),
    );
    await openList(tester, [replaced, ended, floodAlert(now)]);

    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('Flood warning'), lessThan(top('Not active any more')));
    for (final title in ['Old warning', 'Ended warning']) {
      expect(top(title), greaterThan(top('Not active any more')));
      final row = tester.widget<SignRow>(
        find.ancestor(of: find.text(title), matching: find.byType(SignRow)),
      );
      expect(row.tone, RescueTone.info);
    }
    expect(find.textContaining('22 min ago (13:55)'), findsWidgets);

    for (final alert in [replaced, ended]) {
      final band = await openAlert(tester, alert);
      expect(band.hasStripes, isFalse);
      expect(find.text('Do this now'), findsNothing);
      expect(find.text(alert.steps.first), findsNothing);
      expect(find.text('Show safe places on the map'), findsNothing);
    }
  });

  testWidgets('what to do comes before who says so', (tester) async {
    await openAlert(tester, floodAlert(now));
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('Do this now'), lessThan(top('From')));
    expect(find.text('Bole and Kazanchis, until 18:00'), findsOneWidget);

    await tester.tap(find.text('Show safe places on the map'));
    await tester.pumpAndSettle();
    expect(maps, 1);
    expect(find.byType(AlertBand), findsNothing);
  });

  testWidgets('says so when there is no alert', (tester) async {
    await openList(tester, []);
    expect(find.text('There is no alert on this phone.'), findsOneWidget);
    expect(find.textContaining('cannot receive alerts'), findsOneWidget);
  });

  test('every example says that it is one', () {
    for (final alert in exampleAlerts(now)) {
      expect(alert.isExample, isTrue);
      expect(alert.isProvenOfficial, isFalse);
    }
  });
}
