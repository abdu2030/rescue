import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/persistence/stored_server_keys.dart';
import 'package:rescue/core/position/map_point.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/security/server_keys.dart';
import 'package:rescue/features/mesh_status/mesh_status.dart';
import 'package:rescue/features/offline_maps/offline_maps.dart';
import 'package:rescue/features/public_records/domain/record_contents.dart';
import 'package:rescue/features/public_records/public_records.dart';

import '../../support/fake_records.dart';

/// Everything of a page counts at once, or nothing of it.
void main() {
  late DateTime now;
  late RecordsOnPhone phone;
  late StoredRecords stock;

  setUp(() async {
    now = DateTime.utc(2026, 8, 5, 9);
    phone = await RecordsOnPhone.open(() => now);
    stock = phone.stock;
  });
  tearDown(() => phone.database.close());

  Future<void> keep(
    String cursor,
    List<RecordChange> changes, {
    String? after,
    bool hasMore = false,
    bool startsAgain = false,
  }) => stock.keepPage(
    recordsPage(
      cursor,
      changes: changes,
      hasMore: hasMore,
      startsAgain: startsAgain,
    ),
    after: after,
  );

  Future<List<String>> titles() async => [
    for (final alert in (await stock.load()).alerts) alert.title,
  ];

  test('the example of both sides is stored and read again', () async {
    final page = await RecordsPage.read(
      recordsFixture['answer'],
      keys: phone.keys,
      isExercise: true,
      after: null,
    );
    await stock.keepPage(page, after: null);

    final records = await stock.load();
    expect(records.alerts.single.title, 'Heavy rain tonight');
    expect(records.numbers.single.region, 'Addis Ababa');
    final map = records.maps.single;
    expect((map.areaId, map.version), ('download_map_addis_ababa', 3));
    expect(
      (map.madeOn, map.endsOn),
      (DateTime.utc(2026, 7, 24), DateTime.utc(2027, 1, 24)),
    );
    expect(map.toJson(), RecordWriter.exampleOf(PayloadType.download));
    final [flood, shelter] = records.places
      ..sort((a, b) => a.id.compareTo(b.id));
    expect(
      (shelter.kind, shelter.name, shelter.shelter, shelter.freePlaces),
      (PlaceKind.shelter, 'Meskel Square shelter', ShelterState.open, 60),
    );
    expect(shelter.point, MapPoint(9.0105, 38.7613));
    expect(shelter.confirmedAt, DateTime.utc(2026, 8, 5, 8, 20));
    expect((shelter.endsAt, shelter.radiusMeters), (null, null));
    expect((flood.kind, flood.radiusMeters), (PlaceKind.hazard, 300));
    expect(flood.endsAt, DateTime.utc(2026, 8, 6, 8, 55));
    // Everything that this server says is for an exercise.
    expect(shelter.isPractice, isTrue);
    expect(records.fetchedAt, now);
    final settings = await stock.settings();
    expect(settings.recordsEvery, const Duration(minutes: 30));
    expect(settings.changesEvery, const Duration(minutes: 10));
    expect(
      await StoredKnownPhones(phone.database).loadWithdrawn(),
      hasLength(1),
    );
    expect(await phone.subjects(), hasLength(9));
  });

  test('a newer record takes the place of the older one', () async {
    await keep('one', [
      await publishedAlert('alert_a'),
      await publishedAlert('alert_b', headline: 'Fire'),
    ], startsAgain: true);
    await keep('two', after: 'one', [
      await publishedAlert('alert_a', headline: 'Less rain'),
      const RecordRemoved('alert/alert_b'),
      const RecordRemoved('alert/alert_never'),
    ]);
    expect(await titles(), ['Less rain']);
    expect((await stock.bookmark())!.cursor, 'two');
  });

  test('a page counts completely, or not at all', () async {
    await keep('one', [await publishedAlert('alert_a')], startsAgain: true);
    await phone.database.customStatement('''
      CREATE TRIGGER broken BEFORE INSERT ON public_records
      WHEN NEW.subject = 'alert/alert_c'
      BEGIN SELECT RAISE(ABORT, 'The disk is full.'); END
    ''');
    await expectLater(
      keep('two', after: 'one', [
        await publishedAlert('alert_a', headline: 'Less rain'),
        await publishedAlert('alert_b'),
        await publishedAlert('alert_c'),
      ]),
      throwsA(anything),
    );
    expect(await titles(), ['Heavy rain tonight']);
    expect((await stock.bookmark())!.cursor, 'one');
  });

  test('a page for an older question changes nothing', () async {
    await keep('one', [await publishedAlert('alert_a')], startsAgain: true);
    await keep('two', after: 'one', const []);
    await keep('late', after: 'one', const [RecordRemoved('alert/alert_a')]);
    expect(await phone.subjects(), ['alert/alert_a']);
    expect((await stock.bookmark())!.cursor, 'two');
  });

  test('what does not come again is gone at the end, not before', () async {
    await keep('one', [
      await publishedAlert('alert_a'),
      await publishedAlert('alert_b'),
      await publishedAlert('alert_c'),
    ], startsAgain: true);

    await keep(
      'two',
      after: 'one',
      [await publishedAlert('alert_a')],
      startsAgain: true,
      hasMore: true,
    );
    expect(await phone.subjects(), hasLength(3));
    expect((await stock.load()).fetchedAt, isNull);

    // One that this phone cannot read is there nevertheless.
    await keep('three', after: 'two', const [
      RecordNotRead('alert/alert_b'),
      RecordNotRead('alert/alert_d'),
    ]);
    expect(await phone.subjects(), ['alert/alert_a', 'alert/alert_b']);
    expect((await stock.load()).fetchedAt, now);
  });

  test(
    'what an earlier version took, and this one does not, is left out',
    () async {
      final content = RecordWriter.exampleOf(PayloadType.download)
        ..remove('madeOn');
      await keep('one', [
        RecordPublished(
          'download/download_map_addis_ababa',
          payloadType: PayloadType.download,
          message: await RecordWriter.builtIn.record(
            PayloadType.download,
            content,
          ),
        ),
      ], startsAgain: true);
      expect((await stock.load()).maps, isEmpty);
    },
  );

  group('a place', () {
    final rules = (recordsFixture['places']! as Map).cast<String, Object?>();

    test('counts exactly when the server would take it', () async {
      for (final good
          in (rules['good']! as List).cast<Map<String, Object?>>()) {
        expect(
          recordSubject(PayloadType.place, good),
          'place/${good['placeId']}',
          reason: '$good',
        );
      }
      for (final bad in rules['bad']! as List) {
        expect(recordSubject(PayloadType.place, bad), isNull, reason: '$bad');
      }
    });

    test('was not confirmed after it was published', () async {
      await keep('one', [
        await publishedPlace({'confirmedAt': '2026-08-05T23:00:00.000Z'}),
      ], startsAgain: true);
      expect(
        (await stock.load()).places.single.confirmedAt,
        DateTime.utc(2026, 8, 5, 8),
      );
    });

    test('with an end is not on the map after it', () async {
      await keep('one', [
        await publishedPlace({
          'kind': 'blockedRoad',
          'state': null,
          'freePlaces': null,
        }, expiresAt: DateTime.utc(2026, 8, 5, 20)),
      ], startsAgain: true);
      now = DateTime.utc(2026, 8, 5, 19, 59);
      expect((await stock.load()).places, hasLength(1));
      now = DateTime.utc(2026, 8, 5, 20);
      expect((await stock.load()).places, isEmpty);
    });
  });

  test('after an update, the phone asks for everything again', () async {
    await keep('one', [await publishedAlert('alert_a')], startsAgain: true);
    await phone.database.customStatement(
      "UPDATE sync_cursors SET cursor_json = replace(cursor_json, "
      "'\"reader\":${StoredRecords.readerVersion}', '\"reader\":2')",
    );
    expect(await stock.bookmark(), isNull);
    // What it knows still counts meanwhile.
    expect(await titles(), ['Heavy rain tonight']);
    // But it does not know whether the server still says so.
    expect((await stock.load()).fetchedAt, isNull);

    await keep('two', [await publishedAlert('alert_b')], startsAgain: true);
    expect(await phone.subjects(), ['alert/alert_b']);
  });

  test('an alert is not shown longer than a week after its end', () async {
    await keep('one', [await publishedAlert('alert_a')], startsAgain: true);
    now = DateTime.utc(2026, 8, 12, 19);
    expect(await titles(), hasLength(1));
    now = DateTime.utc(2026, 8, 12, 21);
    expect(await titles(), isEmpty);
  });

  group('other server keys', () {
    Future<void> learn(List<String> ids, DateTime at, String cursor) async {
      final message = await RecordWriter.builtIn.keys(ids, createdAt: at);
      await stock.keepPage(
        recordsPage(
          cursor,
          startsAgain: true,
          serverKeys: (named: (ids: {...ids}, at: at), message: message),
        ),
        after: (await stock.bookmark())?.cursor,
      );
    }

    test('are known again after the app was closed', () async {
      final second = await RecordWriter.second.id;
      await learn([second], DateTime.utc(2026, 8), 'one');
      expect(phone.keys.believes(second), isTrue);

      final keys = ServerKeys(await RecordWriter.builtIn.id);
      expect(keys.believes(second), isFalse);
      await loadServerKeys(phone.database, keys);
      expect(keys.believes(second), isTrue);

      // The list of records began again without them, and they are still there.
      await keep('two', after: 'one', const [
        RecordRemoved(serverKeysSubject),
      ], startsAgain: true);
      expect(await phone.subjects(), [serverKeysSubject]);
    });

    test('follow the newest word, also after the app was closed', () async {
      final second = await RecordWriter.second.id;
      await learn([second], DateTime.utc(2026, 8), 'one');
      await learn([], DateTime.utc(2026, 8, 2), 'two');
      await learn([second], DateTime.utc(2026, 8), 'three');

      expect(phone.keys.believes(second), isFalse);
      final keys = ServerKeys(await RecordWriter.builtIn.id);
      await loadServerKeys(phone.database, keys);
      expect(keys.believes(second), isFalse);
    });

    test('do not count when the page was not kept', () async {
      final second = await RecordWriter.second.id;
      await keep('one', const [], startsAgain: true);
      await stock.keepPage(
        recordsPage(
          'late',
          serverKeys: (
            named: (ids: {second}, at: DateTime.utc(2026, 8)),
            message: await RecordWriter.builtIn.keys([second]),
          ),
        ),
        after: 'another question',
      );
      expect(phone.keys.believes(second), isFalse);
      expect(await phone.subjects(), isEmpty);
    });
  });

  test('a blocked phone counts as soon as the page is stored', () async {
    const id = 'dev_0123456789abcdef01234567';
    final known = StoredKnownPhones(phone.database);
    expect(await known.loadWithdrawn(), isEmpty);
    await keep('one', [
      await published('device/$id', PayloadType.deviceRevoked, {
        'deviceId': id,
      }),
    ], startsAgain: true);
    expect(await known.loadWithdrawn(), {id});
  });
}
