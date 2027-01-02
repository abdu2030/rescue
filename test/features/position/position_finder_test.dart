import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/position/position.dart';
import 'package:rescue/core/protocol/incident_payload.dart';
import 'package:rescue/features/position/position.dart';
import 'package:rescue_device/device_reading.dart';

import '../../support/fake_positions.dart';

void main() {
  final start = DateTime.utc(2026, 8, 5, 12);
  late DateTime now;
  late FakePositionReader reader;
  late PositionFinder finder;
  late int changes;
  setUp(() {
    now = start;
    reader = FakePositionReader();
    finder = PositionFinder(reader, clock: () => now);
    changes = 0;
  });

  PositionSearch search({ReportedPlace place = const ReportedPlace()}) {
    final search = finder.search(onChanged: () => changes++, start: place);
    addTearDown(search.dispose);
    return search;
  }

  Future<void> wait(WidgetTester tester, Duration time) async {
    now = now.add(time);
    await tester.pump(time);
  }

  group('what the phone knows already', () {
    test('has the time at which it was measured', () async {
      reader.last = [measured(age: const Duration(hours: 3), accuracy: 17.2)];
      final known = (await finder.lastKnown(isRough: false))!;
      expect(known.capturedAt, start.subtract(const Duration(hours: 3)));
      // Never more exact than it is.
      expect(known.accuracyMeters, 18);
      expect(known.source, PositionSource.gps);
      expect(reader.listeners, 0);
    });

    test('is the one from which the person can be less far away', () async {
      const minute = Duration(minutes: 1);
      reader.last = [
        measured(accuracy: 10, age: minute * 20),
        measured(accuracy: 400, age: minute, isSatellite: false),
        measured(accuracy: 2000),
      ];
      expect((await finder.lastKnown(isRough: false))!.accuracyMeters, 400);
    });

    test('is rounded for somebody who wants to say only the area', () async {
      reader.last = [measured()];
      final known = (await finder.lastKnown(isRough: true))!;
      expect(known.isRounded, isTrue);
      expect(known.accuracyMeters, 500);
    });

    test('does not count when it is old, or could be everywhere', () async {
      reader.last = [
        measured(age: const Duration(hours: 24, seconds: 1)),
        measured(accuracy: 100001),
      ];
      expect(await finder.lastKnown(isRough: false), isNull);
      reader.last = [
        measured(age: const Duration(hours: 24)),
        measured(accuracy: 0),
      ];
      expect((await finder.lastKnown(isRough: false))!.accuracyMeters, 1);
    });
  });

  testWidgets('nothing is measured before somebody chooses', (tester) async {
    reader.last = [measured()];
    final it = search();
    await wait(tester, const Duration(minutes: 5));
    expect((it.choice, it.position, it.isRunning), (null, null, false));
    expect((reader.listeners, reader.questions, changes), (0, 0, 0));
  });

  testWidgets('gets better until it is exact enough, and stops', (
    tester,
  ) async {
    final it = search();
    await it.measure(PositionChoice.exact);
    expect((it.isRunning, it.position, reader.listeners), (true, null, 1));

    reader.find(measured(accuracy: 900, isSatellite: false));
    expect(it.position!.source, PositionSource.network);
    reader.find(measured(accuracy: 40));
    expect((it.position!.accuracyMeters, it.isRunning), (40, true));
    // Worse than what is known already.
    reader.find(measured(accuracy: 90));
    expect(it.position!.accuracyMeters, 40);
    reader.find(measured(accuracy: 20));
    expect((it.position!.accuracyMeters, it.isRunning), (20, false));
    expect((reader.listeners, it.problem), (0, null));
  });

  testWidgets('an exact one of before is not where the phone is now', (
    tester,
  ) async {
    reader.last = [measured(accuracy: 8, age: const Duration(minutes: 4))];
    final it = search();
    await it.measure(PositionChoice.exact);
    expect((it.position!.accuracyMeters, it.isRunning), (8, true));
    // After four minutes on foot, this one is the better one.
    reader.find(measured(accuracy: 60));
    expect(it.position!.accuracyMeters, 60);
  });

  testWidgets('what is older than ten minutes is not shown as the position', (
    tester,
  ) async {
    reader.last = [measured(age: const Duration(minutes: 10, seconds: 1))];
    final it = search();
    await it.measure(PositionChoice.exact);
    expect(it.position, isNull);
  });

  testWidgets('gives up after a minute, and can be asked again', (
    tester,
  ) async {
    final it = search();
    await it.measure(PositionChoice.exact);
    await wait(tester, const Duration(seconds: 59));
    expect(it.isRunning, isTrue);
    await wait(tester, const Duration(seconds: 1));
    expect((it.isRunning, it.problem), (false, PositionProblem.notFound));
    expect(reader.listeners, 0);

    await it.measure(PositionChoice.exact);
    expect((it.isRunning, it.problem), (true, null));
    reader.find(measured(accuracy: 70));
    await wait(tester, const Duration(minutes: 1));
    // Not very exact, but better than nothing.
    expect((it.isRunning, it.problem), (false, null));
    expect(it.position!.accuracyMeters, 70);
  });

  testWidgets('rests while the app is hidden', (tester) async {
    final it = search();
    await it.measure(PositionChoice.exact);
    finder.showApp(isVisible: false);
    expect(reader.listeners, 0);
    await wait(tester, const Duration(hours: 1));
    expect(it.isRunning, isTrue);

    finder.showApp(isVisible: true);
    expect(reader.listeners, 1);
    await wait(tester, const Duration(seconds: 60));
    expect(it.isRunning, isFalse);
  });

  testWidgets('does not begin while the app is hidden', (tester) async {
    finder.showApp(isVisible: false);
    await search().measure(PositionChoice.exact);
    expect(reader.listeners, 0);
    finder.showApp(isVisible: true);
    expect(reader.listeners, 1);
  });

  testWidgets('Android asks only after somebody chose, and only if it may', (
    tester,
  ) async {
    reader.access = PositionAccess.needsPermission;
    final it = search();
    await it.measure(PositionChoice.exact, asks: false);
    expect(
      (reader.questions, it.problem),
      (0, PositionProblem.needsPermission),
    );
    expect((it.isRunning, reader.listeners), (false, 0));

    reader.answer = PositionAccess.blocked;
    await it.measure(PositionChoice.exact);
    expect((reader.questions, it.problem), (1, PositionProblem.blocked));

    reader
      ..access = PositionAccess.needsPermission
      ..answer = PositionAccess.onlyRoughly;
    await it.measure(PositionChoice.exact);
    expect((it.problem, it.isRunning, it.isOnlyRough), (null, true, true));
  });

  for (final (access, problem) in [
    (PositionAccess.blocked, PositionProblem.blocked),
    (PositionAccess.off, PositionProblem.off),
  ]) {
    testWidgets('goes on after the settings of the phone: ${access.name}', (
      tester,
    ) async {
      reader.access = access;
      final it = search();
      await it.measure(PositionChoice.exact);
      expect(it.problem, problem);
      changes = 0;

      // Nothing was changed there, so the page stays quiet.
      finder
        ..showApp(isVisible: false)
        ..showApp(isVisible: true);
      await tester.pump();
      expect((it.problem, it.isRunning, changes), (problem, false, 0));

      reader.access = PositionAccess.ready;
      finder
        ..showApp(isVisible: false)
        ..showApp(isVisible: true);
      await tester.pump();
      expect((it.problem, it.isRunning, reader.listeners), (null, true, 1));
    });
  }

  testWidgets('says that the phone cannot do it', (tester) async {
    reader.access = PositionAccess.missing;
    final it = search();
    await it.measure(PositionChoice.exact);
    expect(it.problem, PositionProblem.missing);
  });

  testWidgets('ends when Android ends it', (tester) async {
    final it = search();
    for (final end in [reader.end, reader.fail]) {
      await it.measure(PositionChoice.exact);
      end();
      await tester.pump();
      expect((it.isRunning, it.problem), (false, PositionProblem.notFound));
    }
  });

  testWidgets('the person changes only how exact it is', (tester) async {
    reader.last = [measured()];
    final it = search();
    await it.measure(PositionChoice.exact);
    final exact = it.position!;
    expect(exact.isRounded, isFalse);

    reader.last = const [];
    await it.choose(PositionChoice.roughly);
    expect((it.position, it.isRunning), (exact.rounded(), false));
    await it.choose(PositionChoice.exact);
    expect((it.position, it.isRunning), (exact, false));

    // It is not the position of now any more.
    now = now.add(const Duration(minutes: 11));
    await it.choose(PositionChoice.roughly);
    expect(it.isRunning, isTrue);
  });

  testWidgets('a rounded one never becomes an exact one', (tester) async {
    final rough = Position.read({
      ...pinAt(addis, at: start).toJson(),
      'source': 'gps',
    })!.rounded();
    final it = search(place: ReportedPlace(position: rough));
    expect((it.choice, it.position), (PositionChoice.roughly, rough));
    await it.choose(PositionChoice.exact);
    expect((it.position, it.isRunning), (null, true));
  });

  testWidgets('a pin and a "no" end the search', (tester) async {
    final it = search();
    await it.measure(PositionChoice.exact);
    final pin = pinAt(addis);
    it.put(pin);
    expect((it.choice, it.position), (PositionChoice.pin, pin));
    expect((it.isRunning, reader.listeners), (false, 0));

    await it.measure(PositionChoice.roughly);
    it.withhold();
    expect((it.choice, it.position), (PositionChoice.none, null));
    expect((it.isRunning, reader.listeners), (false, 0));
  });

  testWidgets('begins with what a report says already', (tester) async {
    final pin = pinAt(addis);
    expect(search(place: ReportedPlace(position: pin)).position, pin);
    expect(
      search(place: const ReportedPlace(isWithheld: true)).choice,
      PositionChoice.none,
    );
  });

  testWidgets('a late answer does not reach the next search', (tester) async {
    final it = search();
    final first = it.measure(PositionChoice.exact);
    it.withhold();
    await first;
    expect((it.choice, it.isRunning), (PositionChoice.none, false));
    expect(reader.listeners, 0);
  });

  testWidgets('a page that is gone hears nothing more', (tester) async {
    final it = finder.search(onChanged: () => changes++);
    final measuring = it.measure(PositionChoice.exact);
    it.dispose();
    await measuring;
    final heard = changes;
    finder
      ..showApp(isVisible: false)
      ..showApp(isVisible: true);
    await wait(tester, const Duration(minutes: 2));
    expect((changes, reader.listeners), (heard, 0));
  });
}
