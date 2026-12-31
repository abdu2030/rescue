import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/core/protocol/receipt_state.dart';
import 'package:rescue/features/delivery_tracking/delivery_tracking.dart';
import 'package:rescue/l10n/texts.dart';

import '../../../../support/tracking_fakes.dart';

void main() {
  late FakeIncidentTracking tracking;
  var opened = 0;
  setUp(() {
    tracking = FakeIncidentTracking([]);
    opened = 0;
  });

  Future<void> follow(
    WidgetTester tester,
    String? incidentId, {
    DateTime? now,
    bool isBroken = false,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: RescueLocalizations.localizationsDelegates,
        home: Scaffold(
          body: IncidentFollower(
            openTracking: () async {
              opened++;
              if (isBroken) throw StateError('no storage');
              return tracking;
            },
            incidentId: incidentId,
            clock: () => now ?? trackingNow,
            build: (way) => ListView(
              children: [
                Text('proven: ${way?.proven}'),
                way?.way ?? const Text('nothing known'),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  TrackedIncident inState(ReceiptState state) => trackedSos(
    updates: [
      trackedUpdate(state: state, receipts: [(state, trackingNow)]),
    ],
  );

  testWidgets('reads nothing before something is saved', (tester) async {
    await follow(tester, null);
    expect(opened, 0);
    expect(find.text('nothing known'), findsOne);

    tracking.incidents = [trackedSos()];
    await follow(tester, 'inc_sos');
    expect(opened, 1);
    expect(find.text('Saved on this phone'), findsOne);
    expect(find.text('proven: null'), findsOne);
  });

  testWidgets('says only what somebody has confirmed', (tester) async {
    await follow(tester, 'inc_sos');
    expect(find.text('nothing known'), findsOne);
    for (final (state, text) in [
      (ReceiptState.queued, 'null'),
      (ReceiptState.failed, 'null'),
      (ReceiptState.relayed, '1 phone nearby is carrying it'),
      (ReceiptState.uploaded, 'Uploaded by a phone with internet'),
      (ReceiptState.received, 'Received by the coordination centre'),
      (ReceiptState.acknowledged, 'Seen by a coordinator'),
      (ReceiptState.verified, 'Checked and confirmed'),
    ]) {
      tracking.say(inState(state));
      await tester.pumpAndSettle();
      expect(find.text('proven: $text'), findsOne);
    }
    expect(opened, 1);
  });

  testWidgets('says nothing about another SOS, or without a storage', (
    tester,
  ) async {
    tracking.incidents = [inState(ReceiptState.received)];
    await follow(tester, 'inc_other');
    expect(find.text('nothing known'), findsOne);
    await tester.pumpWidget(const SizedBox());
    await follow(tester, 'inc_sos', isBroken: true);
    expect(find.text('nothing known'), findsOne);
  });

  testWidgets('says when it became too old', (tester) async {
    tracking.incidents = [inState(ReceiptState.relayed)];
    await follow(
      tester,
      'inc_sos',
      now: trackingNow.add(const Duration(hours: 72)),
    );
    expect(find.text('proven: Too old to pass on'), findsOne);
  });
}
