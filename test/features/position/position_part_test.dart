import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/core/position/position.dart';
import 'package:rescue/core/protocol/incident_payload.dart';
import 'package:rescue/features/position/position.dart';
import 'package:rescue_device/device_reading.dart';

import '../../support/fake_positions.dart';
import '../../support/page_in_app.dart';

void main() {
  final noon = DateTime(2026, 8, 5, 12);
  late FakePositionReader reader;
  late PositionSearch search;
  late List<SettingsPage> opened;
  Position? pin;
  setUp(() {
    reader = FakePositionReader();
    opened = [];
    pin = null;
  });

  Future<void> open(
    WidgetTester tester, {
    ReportedPlace start = const ReportedPlace(),
    bool canWithhold = true,
  }) async {
    final tools = PositionTools(
      finder: PositionFinder(reader, clock: () => noon),
      choosePin: (_) async => pin,
      openSettings: (page) async {
        opened.add(page);
        return true;
      },
    );
    late StateSetter update;
    search = tools.finder.search(onChanged: () => update(() {}), start: start);
    addTearDown(search.dispose);
    await showPage(
      tester,
      Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return PositionPart(
              search: search,
              tools: tools,
              canWithhold: canWithhold,
            );
          },
        ),
      ),
    );
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  testWidgets('has four clear choices, and none is chosen', (tester) async {
    await open(tester);
    for (final label in [
      'Where I am, exactly',
      'Where I am, about 500\u00a0m',
      'A point on the map',
      'No position',
    ]) {
      final button = find.ancestor(
        of: find.text(label),
        matching: find.byType(OutlinedButton),
      );
      expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
    }
    expect(
      find.text('The phone measures only after you choose.'),
      findsOneWidget,
    );
    expect(search.choice, isNull);
  });

  testWidgets('shows how exact it is and how old', (tester) async {
    reader.last = [measured(age: const Duration(minutes: 4), accuracy: 17.1)];
    await open(tester);
    await tap(tester, 'Where I am, exactly');
    expect(find.text('Your position'), findsOneWidget);
    expect(
      find.text('Within about 18 m. 4 min ago (11:56\u00a0AM)'),
      findsOneWidget,
    );
    expect(find.text('The phone still makes it more exact.'), findsOneWidget);

    reader.find(measured(accuracy: 9));
    await tester.pumpAndSettle();
    expect(
      find.text('Within about 9 m. Just now (12:00\u00a0PM)'),
      findsOneWidget,
    );
    expect(find.text('The phone still makes it more exact.'), findsNothing);
    expect(find.text('Measure again'), findsOneWidget);
  });

  testWidgets('shows the area as large as it is', (tester) async {
    await open(tester);
    await tap(tester, 'Where I am, about 500\u00a0m');
    reader.find(measured(accuracy: 9));
    await tester.pumpAndSettle();
    expect(
      find.text('Within about 500 m. Just now (12:00\u00a0PM)'),
      findsOneWidget,
    );
    expect(search.position!.isRounded, isTrue);
  });

  testWidgets('a point on the map counts only when somebody chose one', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, 'A point on the map');
    expect((search.choice, search.position), (null, null));
    pin = pinAt(addis, at: noon);
    await tap(tester, 'A point on the map');
    expect(search.position, pin);
    expect(find.text('Measure again'), findsNothing);
  });

  testWidgets('without a position, words are needed', (tester) async {
    await open(tester);
    await tap(tester, 'No position');
    expect(
      find.text('Describe the place, so that people can find it.'),
      findsOneWidget,
    );
    expect(search.choice, PositionChoice.none);
  });

  testWidgets('what others can read already cannot be withheld', (
    tester,
  ) async {
    await open(tester, canWithhold: false);
    expect(find.text('No position'), findsNothing);
  });

  for (final (access, title, button, page) in [
    (
      PositionAccess.blocked,
      'Android does not let the app find your position',
      'Open app permissions',
      SettingsPage.app,
    ),
    (
      PositionAccess.off,
      'Location is off on this phone',
      'Open location settings',
      SettingsPage.position,
    ),
  ]) {
    testWidgets('leads to the right settings: ${access.name}', (tester) async {
      reader.access = access;
      await open(tester);
      await tap(tester, 'Where I am, exactly');
      expect(find.text(title), findsOneWidget);
      await tap(tester, button);
      expect(opened, [page]);
    });
  }

  testWidgets('says that Android gives only a rough one', (tester) async {
    reader.access = PositionAccess.onlyRoughly;
    await open(tester);
    await tap(tester, 'Where I am, about 500\u00a0m');
    expect(find.textContaining('only a rough position'), findsNothing);
    await tap(tester, 'Where I am, exactly');
    expect(find.textContaining('only a rough position'), findsOneWidget);
  });

  testWidgets('a phone that finds nothing can try again', (tester) async {
    await open(tester);
    await tap(tester, 'Where I am, exactly');
    expect(find.text('Finding your position…'), findsOneWidget);
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(find.text('The phone did not find your position'), findsOneWidget);
    await tap(tester, 'Measure again');
    expect(search.isRunning, isTrue);
  });

  testWidgets('the position in an SOS has three choices', (tester) async {
    PositionChoice? chosen;
    await showPage(
      tester,
      SosPositionPage(
        choice: PositionChoice.exact,
        onChoice: (choice) => chosen = choice,
      ),
    );
    for (final (label, choice) in [
      ('Exactly where I am', PositionChoice.exact),
      ('Only the area, about 500\u00a0m', PositionChoice.roughly),
      ('Nothing', PositionChoice.none),
    ]) {
      await tester.tap(find.text(label));
      expect(chosen, choice);
    }
  });
}
