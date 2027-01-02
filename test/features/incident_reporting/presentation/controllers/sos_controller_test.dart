import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/position/position.dart';
import 'package:rescue/core/protocol/incident_payload.dart';
import 'package:rescue/features/incident_reporting/domain/entities/sos_answer.dart';
import 'package:rescue/features/incident_reporting/domain/incident_reporting_services.dart';
import 'package:rescue/features/incident_reporting/presentation/controllers/sos_controller.dart';
import 'package:rescue/features/position/position.dart';
import 'package:rescue_device/device_reading.dart';

import '../../../../support/evidence_fakes.dart';
import '../../../../support/fake_positions.dart';

void main() {
  final start = DateTime.utc(2026, 8, 7, 11, 18);
  late DateTime now;
  late FakeSosOutbox sos;
  late FakePositionReader reader;
  late SosController controller;
  late bool isOpen;
  setUp(() {
    now = start;
    sos = FakeSosOutbox();
    reader = FakePositionReader();
    isOpen = false;
  });

  void close() {
    if (isOpen) controller.dispose();
    isOpen = false;
  }

  Future<void> save(
    WidgetTester tester, [
    PositionChoice choice = PositionChoice.exact,
  ]) async {
    controller = SosController(
      openServices: () async =>
          IncidentReportingServices(drafts: FakeDraftStore(), sos: sos),
      languageCode: 'en',
      positions: PositionFinder(reader, clock: () => now),
      readPositionChoice: () async => choice,
    );
    isOpen = true;
    addTearDown(close);
    unawaited(controller.save());
    await tester.pump();
    await tester.pump();
  }

  Future<void> find(WidgetTester tester, MeasuredPosition position) async {
    reader.find(position);
    await tester.pump();
  }

  /// What the messages after the SOS say about the place, in this order.
  List<ReportedPlace> told() => [
    for (final answer in sos.answers)
      if (answer is WhereYouAre) answer.place,
  ];

  List<int> accuracies() => [
    for (final place in told()) place.position!.accuracyMeters,
  ];

  testWidgets('the SOS carries what the phone knows already', (tester) async {
    reader.last = [measured(age: const Duration(hours: 5))];
    await save(tester);
    final position = controller.incident!.place.position!;
    expect(position.accuracyMeters, 18);
    expect(position.capturedAt, start.subtract(const Duration(hours: 5)));
    expect(sos.answers, isEmpty);
  });

  testWidgets('an SOS without a position is saved and then gets one', (
    tester,
  ) async {
    await save(tester);
    expect(controller.stage, SosStage.waiting);
    expect(controller.incident!.place, const ReportedPlace());
    expect(controller.search!.isRunning, isTrue);

    await find(tester, measured(accuracy: 12));
    expect(accuracies(), [12]);
    expect(controller.place.position!.accuracyMeters, 12);
    expect(reader.listeners, 0);
  });

  testWidgets('Android asks nothing above an SOS', (tester) async {
    reader.access = PositionAccess.needsPermission;
    await save(tester);
    expect(controller.stage, SosStage.waiting);
    expect(reader.questions, 0);
    expect(controller.search!.problem, PositionProblem.needsPermission);

    // The person pressed the button.
    reader.answer = PositionAccess.ready;
    unawaited(controller.search!.measure(PositionChoice.exact));
    await tester.pump();
    await find(tester, measured(accuracy: 15));
    expect((reader.questions, accuracies().single), (1, 15));
  });

  testWidgets('"none" tells no place, not even one that is known', (
    tester,
  ) async {
    reader.last = [measured()];
    await save(tester, PositionChoice.none);
    await tester.pump(const Duration(minutes: 3));
    expect(controller.incident!.place, const ReportedPlace(isWithheld: true));
    expect((reader.listeners, sos.answers.length), (0, 0));
    close();
    expect(sos.answers, isEmpty);
  });

  testWidgets('"roughly" never tells the exact place', (tester) async {
    reader.last = [measured(age: const Duration(hours: 1))];
    await save(tester, PositionChoice.roughly);
    await find(tester, measured(accuracy: 30));
    await find(tester, measured(accuracy: 5, latitude: 9.05));
    final places = [controller.incident!.place, ...told(), controller.place];
    expect(places.length, greaterThan(2));
    for (final place in places) {
      expect(place.position!.isRounded, isTrue);
      expect(place.position!.accuracyMeters, greaterThanOrEqualTo(500));
    }
  });

  testWidgets('tells at once when the person changes how exact it is', (
    tester,
  ) async {
    await save(tester);
    await find(tester, measured(accuracy: 18));
    for (final choice in [PositionChoice.roughly, PositionChoice.exact]) {
      unawaited(controller.search!.choose(choice));
      await tester.pump();
    }
    expect(
      [for (final place in told()) place.position!.isRounded],
      [false, true, false],
    );
  });

  testWidgets('tells only what helps, because each time is a message', (
    tester,
  ) async {
    await save(tester);
    for (final accuracy in [800, 700, 500, 300, 200, 90, 60, 50, 40, 30]) {
      await find(tester, measured(accuracy: accuracy.toDouble()));
    }
    expect(accuracies(), [800, 200, 50]);
    // The last one is told when it is at least twice as exact.
    await find(tester, measured(accuracy: 20));
    expect(accuracies(), [800, 200, 50, 20]);
  });

  testWidgets('tells at the end when the person is somewhere else', (
    tester,
  ) async {
    reader.last = [measured(age: const Duration(minutes: 9), accuracy: 20)];
    await save(tester);
    // 1.1 km further north.
    await find(tester, measured(accuracy: 19, latitude: 9.0223));
    expect(reader.listeners, 0);
    expect(told().single.position!.point.latitude, closeTo(9.0223, 1e-6));
  });

  testWidgets('stays quiet when the phone is where it was', (tester) async {
    reader.last = [measured(age: const Duration(minutes: 9))];
    await save(tester);
    await find(tester, measured(accuracy: 17));
    expect((reader.listeners, told().length), (0, 0));
  });

  testWidgets('looks for two minutes and not for longer', (tester) async {
    await save(tester);
    await tester.pump(const Duration(seconds: 119));
    expect(reader.listeners, 1);
    await tester.pump(const Duration(seconds: 1));
    expect(reader.listeners, 0);
    expect(controller.search!.problem, PositionProblem.notFound);
  });

  testWidgets('leaving tells the best until then, and stops measuring', (
    tester,
  ) async {
    await save(tester);
    await find(tester, measured(accuracy: 100));
    await find(tester, measured(accuracy: 45));
    expect(accuracies(), [100]);
    close();
    await tester.pump();
    expect(accuracies(), [100, 45]);
    expect(reader.listeners, 0);
  });

  testWidgets('the words and the position do not replace each other', (
    tester,
  ) async {
    await save(tester);
    controller.describePlace('Behind the school');
    await find(tester, measured(accuracy: 15));
    expect(told().last.words, 'Behind the school');
    expect(told().last.position!.accuracyMeters, 15);
    controller.describePlace('In the yard');
    await tester.pump();
    expect(told().last.words, 'In the yard');
    expect(told().last.position!.accuracyMeters, 15);
    expect(controller.isPlaceStored, isTrue);
  });

  testWidgets('does not claim a position that was not stored', (tester) async {
    await save(tester);
    sos.failAnswers = true;
    await find(tester, measured(accuracy: 15));
    expect(controller.isPlaceStored, isFalse);
    expect(controller.answerFailed, isTrue);
    sos.failAnswers = false;
    await controller.storeAgain();
    expect(controller.isPlaceStored, isTrue);
    expect(accuracies(), [15]);
  });

  testWidgets('nothing measures after the SOS', (tester) async {
    for (final finish in [() => controller.cancel(), () => controller.end()]) {
      await save(tester);
      expect(reader.listeners, 1);
      unawaited(finish());
      await tester.pump();
      await tester.pump();
      expect(reader.listeners, 0);
      await tester.pump(const Duration(minutes: 3));
      expect(told(), isEmpty);
      close();
    }
  });

  testWidgets('a retry begins a new search', (tester) async {
    sos.failWrites = true;
    await save(tester);
    expect((controller.stage, reader.listeners), (SosStage.notSaved, 0));
    sos.failWrites = false;
    unawaited(controller.save());
    await tester.pump();
    await tester.pump();
    expect((controller.stage, reader.listeners), (SosStage.waiting, 1));
    expect(controller.place.position, isNull);
  });

  testWidgets('a pin of the person is told at once', (tester) async {
    await save(tester);
    await find(tester, measured(accuracy: 50));
    final pin = pinAt(addis.moved(900, 0), at: now);
    controller.search!.put(pin);
    await tester.pump();
    expect(told().last.position, pin);
    expect(told().last.position!.source, PositionSource.pin);
  });
}
