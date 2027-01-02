import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/core/position/map_point.dart';
import 'package:rescue/features/shared_incidents/shared_incidents.dart';

import '../support/fake_positions.dart';
import '../support/fake_sync.dart';
import '../support/incidents_page.dart';
import '../support/screen_picture.dart';

/// Emergencies on which several members work. New pictures:
/// `flutter test test/pictures --update-goldens`.
void main() {
  DateTime at(int hour, int minute) =>
      DateTime(2026, 8, 5, hour, minute).toUtc();

  Map<IncidentQuestion, IncidentAnswer> answers(
    Map<IncidentQuestion, Object> values,
  ) => {
    for (final MapEntry(key: question, :value) in values.entries)
      question: IncidentAnswer(value),
  };

  /// A flood about which two members disagree.
  Future<IncidentsOnPhone> open({String role = 'responder'}) async {
    final page = await IncidentsOnPhone.open(role: role);
    addTearDown(page.close);
    await page.fetch([
      if (role == 'responder')
        await assigned(
          IncidentsOnPhone.me,
          writtenAt: at(11, 20),
          content: {'incidentId': testIncident},
        ),
      await said(
        'acc_dawit',
        '1',
        writtenAt: at(11, 31),
        answers: answers({
          IncidentQuestion.incidentType: 'flood',
          IncidentQuestion.peopleAffected: 3,
          IncidentQuestion.place: 'Bole, near the river',
        }),
        note: 'The road from the market is under water.',
      ),
      await said(
        'acc_sara',
        '2',
        writtenAt: at(11, 48),
        answers: answers({
          IncidentQuestion.peopleAffected: 5,
          IncidentQuestion.hasInjuredOrTrapped: true,
        }),
        note: 'Two children are on the roof of the school.',
      ),
    ]);
    return page;
  }

  testWidgets('list', (tester) async {
    final page = await open(role: 'coordinator');
    await page.fetch([
      await said(
        'acc_dawit',
        '3',
        incidentId: 'inc_${'6' * 32}',
        writtenAt: at(10, 5),
        answers: answers({
          IncidentQuestion.incidentType: 'fire',
          IncidentQuestion.place: 'Arada, behind the post office',
        }),
      ),
      await said(
        'acc_dawit',
        '4',
        incidentId: 'inc_${'7' * 32}',
        writtenAt: at(9, 5),
        note: 'Somebody is calling from the hill.',
      ),
    ]);
    await takePictures(tester, 'incidents', page.list);
  });

  testWidgets('empty list', (tester) async {
    final page = await IncidentsOnPhone.open();
    addTearDown(page.close);
    await takePictures(tester, 'incidents_none', page.list);
  });

  testWidgets('different answers', (tester) async {
    final page = await open();
    await takePictures(tester, 'incident_differ', page.page);
  });

  testWidgets('what is known', (tester) async {
    final page = await open();
    await page.controller.say(
      page.incident!,
      answers: {IncidentQuestion.urgency: 'high'},
    );
    await takePictures(
      tester,
      'incident_known',
      page.page,
      act: () => tester.scrollUntilVisible(
        find.byIcon(Icons.dangerous),
        200,
        scrollable: find.byType(Scrollable).first,
      ),
    );
  });

  testWidgets('a decision', (tester) async {
    final page = await open(role: 'coordinator');
    await takePictures(
      tester,
      'incident_decide',
      page.page,
      act: () async {
        final button = find.byType(FilledButton).first;
        await tester.ensureVisible(button);
        await tester.pump();
        await tester.tap(button);
      },
    );
  });

  testWidgets('an answer', (tester) async {
    final page = await open();
    await takePictures(
      tester,
      'incident_answer',
      page.page,
      act: () async {
        final row = find.byIcon(Icons.flood);
        await tester.ensureVisible(row);
        await tester.pump();
        await tester.tap(row);
      },
    );
  });

  testWidgets('a pin', (tester) async {
    final page = await open();
    page.chosenPoint = pinAt(MapPoint(8.995, 38.79), accuracyMeters: 44);
    await page.controller.say(
      page.incident!,
      answers: {
        IncidentQuestion.urgency: 'high',
        IncidentQuestion.position: page.chosenPoint!.toJson(),
      },
    );
    await takePictures(
      tester,
      'incident_pin',
      page.page,
      act: () async {
        final row = find.byIcon(Icons.pin_drop);
        await tester.ensureVisible(row);
        await tester.pump();
        await tester.tap(row);
      },
    );
  });

  testWidgets('a note', (tester) async {
    final page = await open();
    await takePictures(
      tester,
      'incident_note',
      page.page,
      act: () async {
        final button = find.byIcon(Icons.edit_note);
        await tester.ensureVisible(button);
        await tester.pump();
        await tester.tap(button);
      },
    );
  });

  testWidgets('everything', (tester) async {
    final page = await open(role: 'coordinator');
    await page.controller.say(
      page.incident!,
      answers: {IncidentQuestion.peopleAffected: 5},
    );
    await takePictures(
      tester,
      'incident_history',
      page.page,
      act: () async {
        final row = find.byIcon(Icons.fact_check);
        await tester.ensureVisible(row);
        await tester.pump();
        await tester.tap(row);
      },
    );
  });
}
