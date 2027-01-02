import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/app/theme/rescue_theme.dart';
import 'package:rescue/features/offline_maps/offline_maps.dart';
import 'package:rescue/l10n/texts.dart';

import '../../support/shown_maps.dart';

/// What a person reads about the maps, and what the buttons do.
void main() {
  final addis = shownEdition();
  final older = shownEdition(version: 2, madeOn: DateTime.utc(2026, 6, 20));

  Future<ShownMaps> show(
    WidgetTester tester,
    MapArea area, {
    DateTime? now,
  }) async {
    final maps = ShownMaps(areas: [area], now: now);
    tester.view
      ..physicalSize = const Size(400, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: RescueTheme.light(),
        localizationsDelegates: RescueLocalizations.localizationsDelegates,
        home: maps.screen(),
      ),
    );
    expect(maps.wanted, ['look']);
    maps.wanted.clear();
    return maps;
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  testWidgets('a map shows its size, age, and last day', (tester) async {
    await show(tester, MapArea(id: 'addis', update: addis));
    expect(find.text('48.0 MB, version 3'), findsOneWidget);
    expect(find.text('Made 12 days ago (Jul 24, 2026)'), findsOneWidget);
    expect(find.text('Good until Jan 24, 2027'), findsOneWidget);
  });

  testWidgets('without the right date it shows only the day', (tester) async {
    await show(
      tester,
      MapArea(id: 'addis', active: addis),
      now: DateTime(2015),
    );
    expect(find.text('Made on Jul 24, 2026'), findsOneWidget);
    expect(find.text('Saved on this phone'), findsOneWidget);
  });

  testWidgets('a map is saved over Wi-Fi without a question', (tester) async {
    final maps = await show(tester, MapArea(id: 'addis', update: addis));
    await tap(tester, 'Save this map');
    expect(maps.wanted, ['load addis']);
  });

  group('mobile data', () {
    for (final (answer, wanted) in [
      ('Use mobile data now', ['load addis also mobile']),
      ('Wait for Wi-Fi', ['load addis']),
      ('Do nothing', <String>[]),
    ]) {
      testWidgets('"$answer"', (tester) async {
        final maps = await show(tester, MapArea(id: 'addis', update: addis));
        maps.isMetered = true;
        await tap(tester, 'Save this map');
        expect(maps.wanted, isEmpty);
        expect(
          find.text('It has 48.0 MB. That may cost money.'),
          findsOneWidget,
        );
        await tap(tester, answer);
        expect(maps.wanted, wanted);
      });
    }

    testWidgets('only the rest of a map counts', (tester) async {
      final maps = await show(
        tester,
        MapArea(id: 'addis', loading: shownLoading(addis), hold: MapHold.wifi),
      );
      maps.isMetered = true;
      await tap(tester, 'Use mobile data');
      expect(find.text('It has 35.5 MB. That may cost money.'), findsOneWidget);
    });
  });

  testWidgets('a map that is loading can pause or stop', (tester) async {
    final maps = await show(
      tester,
      MapArea(id: 'addis', loading: shownLoading(addis)),
    );
    expect(find.text('Loading: 12.5 MB of 48.0 MB'), findsOneWidget);
    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bar.value, closeTo(0.26, 0.001));
    await tap(tester, 'Pause');
    await tap(tester, 'Stop and delete this part');
    expect(maps.wanted, ['pause addis', 'stop addis']);
  });

  for (final hold in [MapHold.paused, MapHold.server]) {
    testWidgets('a map goes on when somebody wants it: ${hold.name}', (
      tester,
    ) async {
      final maps = await show(
        tester,
        MapArea(id: 'addis', loading: shownLoading(addis), hold: hold),
      );
      await tap(tester, 'Go on');
      expect(maps.wanted, ['load addis']);
    });
  }

  testWidgets('a map that is checked is not called saved', (tester) async {
    await show(
      tester,
      MapArea(id: 'addis', loading: shownLoading(addis, megabytes: 48)),
    );
    expect(find.text('Checking the whole file'), findsOneWidget);
    expect(find.text('Saved on this phone'), findsNothing);
    expect(find.text('Pause'), findsNothing);
  });

  testWidgets('deleting asks first', (tester) async {
    final maps = await show(tester, MapArea(id: 'addis', active: addis));
    await tap(tester, 'Delete this map');
    expect(
      find.text('Without internet you cannot get it back.'),
      findsOneWidget,
    );
    await tap(tester, 'Keep it');
    expect(maps.wanted, isEmpty);
    await tap(tester, 'Delete this map');
    await tap(tester, 'Delete it');
    expect(maps.wanted, ['remove addis']);
  });

  testWidgets('going back asks first, and names the day', (tester) async {
    final maps = await show(
      tester,
      MapArea(id: 'addis', active: addis, earlier: older),
    );
    await tap(tester, 'Use the earlier map');
    expect(find.text('Go back to the map from Jun 20, 2026?'), findsOneWidget);
    await tap(tester, 'Keep the newer map');
    expect(maps.wanted, isEmpty);
    await tap(tester, 'Use the earlier map');
    await tap(tester, 'Go back');
    expect(maps.wanted, ['goBack addis']);
  });

  group('a saved map', () {
    for (final (name, area, now, text) in [
      (
        'of 29 days is saved',
        MapArea(id: 'addis', active: addis),
        DateTime(2026, 8, 22),
        'Saved on this phone',
      ),
      (
        'of 30 days is old',
        MapArea(id: 'addis', active: addis),
        DateTime(2026, 8, 24),
        'Older than 30 days. It still works, but update it.',
      ),
      (
        'after its last day is too old',
        MapArea(id: 'addis', active: addis),
        DateTime(2027, 1, 26),
        'Too old. Roads and places may have changed.',
      ),
      (
        'that the server took back may be wrong',
        MapArea(id: 'addis', active: addis, withdrawnAt: DateTime(2026, 8, 4)),
        DateTime(2026, 8, 5),
        'The server took this map back. It may be wrong.',
      ),
    ]) {
      testWidgets(name, (tester) async {
        await show(tester, area, now: now);
        expect(find.text(text), findsOneWidget);
        // Whatever it says, the map is still there.
        expect(find.text('Delete this map'), findsOneWidget);
      });
    }

    testWidgets('says when the phone deletes it', (tester) async {
      await show(
        tester,
        MapArea(id: 'addis', active: addis, withdrawnAt: DateTime(2026, 8, 4)),
      );
      expect(
        find.text('This phone deletes it on Aug 11, 2026.'),
        findsOneWidget,
      );
    });
  });
}
