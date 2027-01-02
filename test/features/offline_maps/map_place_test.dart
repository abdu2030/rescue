import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/position/map_point.dart';
import 'package:rescue/features/offline_maps/offline_maps.dart';

import '../../support/map_on_screen.dart';

void main() {
  final now = DateTime.utc(2026, 8, 5, 12);
  final here = MapPoint(9.01, 38.76);

  MapPlace place({
    String id = 'place_a',
    PlaceKind kind = PlaceKind.shelter,
    double away = 500,
    Duration age = const Duration(hours: 1),
    ShelterState? shelter = ShelterState.open,
    int? radiusMeters,
    DateTime? endsAt,
  }) => testPlace(
    id: id,
    kind: kind,
    point: here.moved(away, 90),
    confirmedAt: now.subtract(age),
    shelter: kind == PlaceKind.shelter ? shelter : null,
    radiusMeters: radiusMeters,
    endsAt: endsAt,
  );

  test('after six hours nobody knows whether it is still so', () {
    bool isLately(Duration age, [DateTime? at]) =>
        place(age: age).isConfirmedLately(at ?? now);
    expect(isLately(const Duration(hours: 5, minutes: 59)), isTrue);
    expect(isLately(const Duration(hours: 6)), isFalse);
    // The clock of one of the phones is a little or very wrong.
    expect(isLately(const Duration(minutes: -9)), isTrue);
    expect(isLately(const Duration(minutes: -11)), isFalse);
    expect(isLately(Duration.zero, DateTime.utc(1970, 1, 2)), isFalse);
  });

  test('a warning is over at its end, and not on a phone without time', () {
    final flood = place(kind: PlaceKind.hazard, radiusMeters: 300, endsAt: now);
    expect(flood.hasEnded(now.subtract(const Duration(seconds: 1))), isFalse);
    expect(flood.hasEnded(now), isTrue);
    expect(flood.hasEnded(DateTime.utc(1970, 1, 2)), isFalse);
    expect(place().hasEnded(now), isFalse);
  });

  group('the nearest safe place', () {
    String? nearest(List<MapPlace> places) {
      final there = nearestSafePlace(places, here, now: now)?.id;
      // It does not matter in which order the phone learned of them.
      expect(nearestSafePlace(places.reversed, here, now: now)?.id, there);
      return there;
    }

    test('is the one with the shortest way', () {
      expect(nearest([]), isNull);
      expect(
        nearest([
          place(id: 'far', away: 900),
          place(id: 'near', away: 300),
          place(id: 'hospital', kind: PlaceKind.hospital, away: 400),
        ]),
        'near',
      );
      expect(nearest([place(id: 'b'), place(id: 'a')]), 'a');
    });

    test('is never full, closed, or a danger', () {
      expect(
        nearest([
          place(id: 'full', away: 100, shelter: ShelterState.full),
          place(id: 'closed', away: 100, shelter: ShelterState.closed),
          place(id: 'road', away: 50, kind: PlaceKind.blockedRoad),
          place(id: 'emergency', away: 50, kind: PlaceKind.emergency),
          place(id: 'open', away: 2000),
        ]),
        'open',
      );
    });

    test('is not inside of a danger area', () {
      final flood = place(
        id: 'flood',
        kind: PlaceKind.hazard,
        away: 300,
        radiusMeters: 100,
      );
      final places = [place(id: 'wet', away: 350), place(id: 'dry', away: 450)];
      expect(nearest([flood, ...places]), 'dry');
      final over = place(
        kind: PlaceKind.hazard,
        away: 300,
        radiusMeters: 100,
        endsAt: now,
      );
      expect(nearest([over, ...places]), 'wet');
    });

    test('is one that was confirmed lately, if that is not twice as far', () {
      final doubtful = place(
        id: 'doubtful',
        away: 500,
        age: const Duration(hours: 7),
      );
      expect(nearest([doubtful]), 'doubtful');
      expect(nearest([doubtful, place(id: 'sure', away: 990)]), 'sure');
      expect(nearest([doubtful, place(id: 'sure', away: 1010)]), 'doubtful');
    });
  });
}
