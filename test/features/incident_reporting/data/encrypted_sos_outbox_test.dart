import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/position/map_point.dart';
import 'package:rescue/core/position/position.dart';
import 'package:rescue/core/protocol/compact_form.dart';
import 'package:rescue/core/protocol/incident_payload.dart';
import 'package:rescue/features/incident_reporting/data/encrypted_sos_outbox.dart';
import 'package:rescue/features/incident_reporting/domain/entities/sos_answer.dart';
import 'package:rescue/features/incident_reporting/domain/incident_reporting_services.dart';
import 'package:rescue_device/device_reading.dart';

import '../../../support/fake_positions.dart';
import '../../../support/open_sealed.dart';
import '../../../support/stored_phone.dart';

void main() {
  late DateTime now;
  late TestCentre centre;
  late StoredPhone phone;
  late Future<DeviceReading> Function() readDevice;
  setUp(() async {
    now = DateTime.utc(2026, 8, 7, 12);
    centre = await TestCentre.create();
    // An SOS that is no exercise needs more letters.
    phone = StoredPhone(
      1,
      centreKey: centre.key,
      clock: () => now,
      isExercise: false,
    );
    addTearDown(phone.close);
    readDevice = () async => const DeviceReading(batteryPercent: 100);
  });

  EncryptedSosOutbox outbox() => EncryptedSosOutbox(
    phone.outbox,
    readDevice: () => readDevice(),
    clock: () => now,
  );

  Future<Map<String, Object?>> payload(String incidentId) async =>
      jsonDecode((await phone.message(incidentId)).payloadJson)
          as Map<String, Object?>;

  Position at(MapPoint point, {int accuracyMeters = 18}) => Position(
    point,
    accuracyMeters: accuracyMeters,
    capturedAt: now.subtract(const Duration(minutes: 4, milliseconds: 123)),
    source: PositionSource.network,
  );

  test('an SOS says where, how exactly, and since when', () async {
    final place = ReportedPlace(position: at(addis));
    final saved = await outbox().save(
      languageCode: 'am',
      findPlace: () async => place,
    );
    expect(saved.place, place);
    expect((await payload(saved.incidentId))['location'], {
      'latitudeE7': 90123456,
      'longitudeE7': 387612345,
      'accuracyMeters': 18,
      'capturedAt': '2026-08-07T11:55:59.877Z',
      'source': 'network',
    });
  });

  test('with the largest position, an SOS stays below 1 KB', () async {
    final saved = await outbox().save(
      languageCode: 'am',
      findPlace: () async => ReportedPlace(
        position: at(MapPoint(-89.9, -179.9), accuracyMeters: 99999).rounded(),
      ),
    );
    now = now.add(sosCancelWindow);
    final given = (await phone.give(saved.incidentId))!;
    final location =
        (await centre.open(given))['location']! as Map<String, Object?>;
    expect(location['accuracyMeters'], 100000);
    expect(location['isRounded'], isTrue);
    expect(encodeCompact(given).length, lessThan(maxCompactBytes));
  });

  test('the SOS is stored before anybody looks for the place', () async {
    final saved = await outbox().save(
      languageCode: 'am',
      findPlace: () async {
        final rows = await phone.database
            .customSelect('SELECT * FROM unsigned_incidents')
            .get();
        expect(rows, hasLength(1));
        return ReportedPlace(position: at(addis));
      },
    );
    expect(saved.place.position, isNotNull);
  });

  test('neither the place nor the battery can hold an SOS back', () async {
    readDevice = () => Completer<DeviceReading>().future;
    for (final findPlace in <Future<ReportedPlace> Function()>[
      () => Completer<ReportedPlace>().future,
      () async => throw StateError('broken'),
      () => throw StateError('broken at once'),
    ]) {
      final time = Stopwatch()..start();
      final saved = await outbox().save(
        languageCode: 'am',
        findPlace: findPlace,
      );
      expect(time.elapsedMilliseconds, lessThan(1500));
      expect(saved.place, const ReportedPlace());
      final sos = await payload(saved.incidentId);
      expect(sos['location'], {'source': 'unknown'});
      expect(sos, isNot(contains('batteryPercent')));
    }
  });

  test('one of them comes although the other does not', () async {
    final saved = await outbox().save(
      languageCode: 'am',
      findPlace: () => Completer<ReportedPlace>().future,
    );
    expect((await payload(saved.incidentId))['batteryPercent'], 100);
  });

  test('says that the person gives no place', () async {
    final saved = await outbox().save(
      languageCode: 'am',
      findPlace: () async => const ReportedPlace(isWithheld: true),
    );
    expect((await payload(saved.incidentId))['location'], {
      'source': 'withheld',
    });
  });

  test('a place that was found later is a change of its own', () async {
    final sos = outbox();
    final saved = await sos.save(languageCode: 'am', findPlace: unknownPlace);
    final place = ReportedPlace(words: 'In the yard', position: at(addis));
    await sos.add(saved.incidentId, WhereYouAre(place));
    final rows = await phone.database
        .customSelect(
          'SELECT payload_json FROM outbound_messages '
          "WHERE payload_type = 'incident.corrected.v1'",
        )
        .get();
    final last =
        jsonDecode(rows.single.read<String>('payload_json'))
            as Map<String, Object?>;
    expect(last['changes'], {'location': place.toJson()});
    expect(last['revisionNumber'], 2);
  });
}
