import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/l10n/texts.dart';
import 'package:rescue/app/theme/rescue_theme.dart';
import 'package:rescue/core/identifiers/short_code.dart';
import 'package:rescue/features/incident_reporting/domain/incident_reporting_services.dart';
import 'package:rescue/features/incident_reporting/presentation/pages/sos_screen.dart';

import '../../../../support/evidence_fakes.dart';

void main() {
  late FakeSosOutbox sos;
  setUp(() => sos = FakeSosOutbox());

  Future<void> openScreen(
    WidgetTester tester, {
    Future<IncidentReportingServices> Function()? openServices,
    double textScale = 1,
  }) async {
    // A small phone.
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: RescueLocalizations.localizationsDelegates,
        theme: RescueTheme.light(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: SosScreen(
          openServices:
              openServices ??
              () async =>
                  IncidentReportingServices(drafts: FakeDraftStore(), sos: sos),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  testWidgets('says that it is saved only after it is stored', (tester) async {
    final opening = Completer<IncidentReportingServices>();
    await openScreen(tester, openServices: () => opening.future);
    expect(find.text('Saving your SOS'), findsOneWidget);
    expect(find.textContaining('saved'), findsNothing);

    opening.complete(
      IncidentReportingServices(drafts: FakeDraftStore(), sos: sos),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('SOS saved on this phone'), findsOneWidget);
    expect(find.text(shortCodeFor('inc_sos_1')), findsOneWidget);
    expect(find.text('Not passed on yet'), findsOneWidget);
    expect(find.text('Not yet'), findsNWidgets(4));
    expect(find.text('37 %'), findsOneWidget);
    for (final claim in ['Sent', 'Delivered', 'Received']) {
      expect(find.textContaining(claim), findsNothing);
    }
  });

  testWidgets('counts down and then allows leaving', (tester) async {
    await openScreen(tester);
    expect(find.textContaining('10 seconds to cancel'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    expect(find.textContaining('7 seconds to cancel'), findsOneWidget);

    await tester.pump(const Duration(seconds: 7));
    expect(find.textContaining('seconds to cancel'), findsNothing);
    expect(find.text('Close this page'), findsOneWidget);
    expect(sos.saved, hasLength(1));
  });

  testWidgets('cancels, and can save a new one after a mistake', (
    tester,
  ) async {
    await openScreen(tester);
    await tester.tap(find.text('Cancel SOS'));
    await tester.pump();

    expect(sos.cancelled, ['inc_sos_1']);
    expect(find.text('SOS cancelled'), findsOneWidget);
    expect(find.text(shortCodeFor('inc_sos_1')), findsNothing);
    await tester.pump(const Duration(seconds: 11));
    expect(find.text('SOS cancelled'), findsOneWidget);

    await tester.tap(find.text('Save a new SOS'));
    await tester.pump();
    expect(sos.saved, hasLength(2));
    expect(find.text('SOS saved on this phone'), findsOneWidget);
    await tester.pump(const Duration(seconds: 11));
  });

  testWidgets('does not claim a cancellation that failed', (tester) async {
    sos.failCancel = true;
    await openScreen(tester);
    await tester.tap(find.text('Cancel SOS'));
    await tester.pump();

    expect(find.text('The SOS was not cancelled'), findsOneWidget);
    expect(find.text('SOS saved on this phone'), findsOneWidget);
    await tester.pump(const Duration(seconds: 11));
  });

  testWidgets('says that a cancellation follows an SOS that was passed on', (
    tester,
  ) async {
    sos.wasPassedOn = true;
    await openScreen(tester);
    await tester.tap(find.text('Cancel SOS'));
    await tester.pump();

    expect(find.text('SOS cancelled'), findsOneWidget);
    expect(find.textContaining('No other phone has it'), findsNothing);
    expect(
      find.textContaining('A signed cancellation is saved on this phone'),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 11));
  });

  testWidgets('can skip the waiting time', (tester) async {
    await openScreen(tester);
    await tester.tap(find.text('Do not wait'));
    await tester.pump();

    expect(sos.released, ['inc_sos_1']);
    expect(find.textContaining('seconds to cancel'), findsNothing);
    expect(find.text('Not passed on yet'), findsOneWidget);
  });

  testWidgets('says clearly when nothing was stored, and retries', (
    tester,
  ) async {
    sos.failWrites = true;
    await openScreen(tester);
    expect(find.text('SOS not saved'), findsOneWidget);
    expect(find.text('SOS saved on this phone'), findsNothing);

    sos.failWrites = false;
    await tester.tap(find.text('Try again'));
    await tester.pump();
    await tester.pump();
    expect(find.text('SOS saved on this phone'), findsOneWidget);
    await tester.pump(const Duration(seconds: 11));
  });

  testWidgets('never claims to be saved without encrypted storage', (
    tester,
  ) async {
    await openScreen(
      tester,
      openServices: () async =>
          IncidentReportingServices(drafts: FakeDraftStore()),
    );
    expect(find.text('SOS not saved'), findsOneWidget);
  });

  testWidgets('keeps large buttons with very large text', (tester) async {
    await openScreen(tester, textScale: 2);
    for (final label in ['Cancel SOS', 'Do not wait']) {
      final button = find.ancestor(
        of: find.text(label),
        matching: find.bySubtype<ButtonStyleButton>(),
      );
      expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
      expect(button.hitTestable(), findsOneWidget);
    }
    await tester.pump(const Duration(seconds: 11));
  });
}
