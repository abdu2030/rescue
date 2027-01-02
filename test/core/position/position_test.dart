import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/position/map_point.dart';
import 'package:rescue/core/position/position.dart';
import 'package:rescue/core/protocol/incident_payload.dart';

import '../../support/fake_positions.dart';

void main() {
  final square = MapPoint(9.0105, 38.7613);
  final noon = DateTime.utc(2026, 8, 5, 12);
  final fixture =
      jsonDecode(
            File('docs/protocol/fixtures/positions.v1.json').readAsStringSync(),
          )
          as Map<String, Object?>;

  for (final MapEntry(key: name, value: json)
      in (fixture['good']! as Map<String, Object?>).entries) {
    test('can be: $name', () {
      final position = Position.read(json)!;
      expect(position.toJson(), json);
      expect(Position.read(position.toJson()), position);
    });
  }
  for (final MapEntry(key: name, value: json)
      in (fixture['bad']! as Map<String, Object?>).entries) {
    test('cannot be: $name', () => expect(Position.read(json), isNull));
  }

  test('differs in everything that it says', () {
    final json =
        (fixture['good']! as Map<String, Object?>)['measured with satellites']!
            as Map<String, Object?>;
    final position = Position.read(json)!;
    for (final change in <String, Object>{
      'latitudeE7': 90123457,
      'longitudeE7': 387612346,
      'accuracyMeters': 19,
      'capturedAt': '2026-08-07T10:00:00.001Z',
      'source': 'network',
      'isRounded': true,
    }.entries) {
      expect(
        Position.read({...json, change.key: change.value}),
        isNot(position),
        reason: change.key,
      );
    }
    // No message keeps less than a millisecond.
    expect(
      Position(
        position.point,
        accuracyMeters: position.accuracyMeters,
        capturedAt: position.capturedAt.add(const Duration(microseconds: 9)),
        source: position.source,
      ),
      position,
    );
  });

  group('rounded', () {
    test('is the same on every phone', () {
      for (final pair in fixture['rounded']! as List<Object?>) {
        final {'exact': exact, 'rounded': rounded} =
            pair! as Map<String, Object?>;
        expect(Position.read(exact)!.rounded().toJson(), rounded);
      }
    });

    test('tells nobody more than the area, and is never wrong', () {
      final random = Random(1);
      final told = <MapPoint>{};
      for (var i = 0; i < 2000; i++) {
        // Somewhere in Addis Ababa, 200 m wide.
        final exact = Position(
          square.moved(random.nextDouble() * 200, random.nextDouble() * 360),
          accuracyMeters: 1 + random.nextInt(60),
          capturedAt: noon,
          source: PositionSource.gps,
        );
        final rounded = exact.rounded();
        told.add(rounded.point);
        expect(rounded.accuracyMeters, greaterThanOrEqualTo(500));
        expect(
          rounded.point.distanceTo(exact.point) + exact.accuracyMeters,
          lessThanOrEqualTo(rounded.accuracyMeters + 1),
        );
      }
      // The same few points again and again, so many reports say no more.
      expect(told.length, lessThanOrEqualTo(4));
    });

    test('works everywhere on the earth, and only once', () {
      for (var latitude = -90.0; latitude <= 90; latitude += 7.5) {
        for (var longitude = -180.0; longitude <= 180; longitude += 22.5) {
          final exact = Position(
            MapPoint(latitude, longitude),
            accuracyMeters: 10,
            capturedAt: noon,
            source: PositionSource.network,
          );
          final rounded = exact.rounded();
          expect(Position.read(rounded.toJson()), rounded);
          expect(rounded.rounded(), rounded);
          expect(rounded.point.distanceTo(exact.point), lessThan(455));
        }
      }
    });
  });

  test('a pin is as exact as the map is large', () {
    for (final (metersPerDot, accuracy) in [
      (.3, 10),
      (2.0, 44),
      (20.01, 441),
      (1000000.0, 100000),
    ]) {
      expect(
        Position.chosen(
          square,
          metersPerDot: metersPerDot,
          at: noon,
        ).accuracyMeters,
        accuracy,
      );
    }
  });

  test('one that is rough gives no direction to what is near', () {
    Position pin(int accuracy) => pinAt(square, accuracyMeters: accuracy);
    for (final (accuracy, away, isThere, isRough) in [
      (10, 9.0, true, false),
      (10, 11.0, false, false),
      (50, 49.0, true, false),
      (51, 20.0, false, true),
      (1500, 1240.0, false, true),
      (1500, 2990.0, false, true),
      (1500, 3010.0, false, false),
    ]) {
      final other = square.moved(away, 200);
      expect(
        (pin(accuracy).isAt(other), pin(accuracy).isTooRoughFor(other)),
        (isThere, isRough),
        reason: '$accuracy $away',
      );
    }
  });

  test('two nearby mean the same place', () {
    Position pin(double away, int accuracy) =>
        pinAt(square.moved(away, 90), accuracyMeters: accuracy);
    expect(pin(0, 10).meansSameAs(pin(99, 10)), isTrue);
    expect(pin(0, 10).meansSameAs(pin(101, 10)), isFalse);
    expect(pin(0, 400).meansSameAs(pin(409, 10)), isTrue);
    expect(pin(0, 400).meansSameAs(pin(411, 10)), isFalse);
  });

  group('what a report says about its place', () {
    final gate = pinAt(square, at: noon);

    test('has one source for each way to say it', () {
      for (final (place, json) in [
        (const ReportedPlace(), {'source': 'unknown'}),
        (const ReportedPlace(words: '  '), {'source': 'unknown'}),
        (const ReportedPlace(isWithheld: true), {'source': 'withheld'}),
        (
          const ReportedPlace(words: ' Behind the school '),
          {'source': 'reporterDescription', 'description': 'Behind the school'},
        ),
        (
          const ReportedPlace(words: 'Near the bridge', isWithheld: true),
          {'source': 'withheld', 'description': 'Near the bridge'},
        ),
        (ReportedPlace(position: gate), gate.toJson()),
        (
          ReportedPlace(words: 'At the gate', position: gate),
          {...gate.toJson(), 'description': 'At the gate'},
        ),
      ]) {
        expect(place.toJson(), json);
        expect(ReportedPlace.read(json), place, reason: '$json');
        expect(place.isUnsaid, json['source'] == 'unknown');
      }
    });

    test('keeps the words when a position is of an unknown kind', () {
      final place = ReportedPlace.read({
        ...gate.toJson(),
        'source': 'drone',
        'description': 'At the gate',
      })!;
      expect(place, const ReportedPlace(words: 'At the gate'));
      expect(ReportedPlace.read('At the gate'), isNull);
      expect(ReportedPlace.read(null), isNull);
    });

    test('changes one part and keeps the other', () {
      const words = ReportedPlace(words: 'At the gate');
      final both = words.withPosition(gate);
      expect(both, ReportedPlace(words: 'At the gate', position: gate));
      expect(both.withWords('In the yard').position, gate);
      expect(
        both.withPosition(null, isWithheld: true),
        const ReportedPlace(words: 'At the gate', isWithheld: true),
      );
    });
  });
}
