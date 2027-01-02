import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/security/envelope_signing.dart';
import 'package:rescue/core/security/offline_authorisation.dart';
import 'package:rescue/core/security/server_keys.dart';

import '../../support/memory_device_identities.dart';

/// Reads what the real server signed, see `docs/protocol/fixtures/`.
void main() {
  final example =
      jsonDecode(
            File(
              'docs/protocol/fixtures/device-registration.v1.json',
            ).readAsStringSync(),
          )
          as Map<String, Object?>;

  DeviceEnvelopeSigner signerFor(String label) => DeviceEnvelopeSigner(
    MemoryDeviceIdentities.withSeed(
      sha256.convert(utf8.encode(example[label]! as String)).bytes,
    ),
  );

  final server = signerFor('serverKeyLabel');
  final phone = signerFor('testKeyLabel');
  late String serverId;
  late String deviceId;
  setUpAll(() async {
    serverId = (await server.identity()).deviceId;
    deviceId = (await phone.identity()).deviceId;
  });

  Map<String, Object?> written() =>
      jsonDecode(jsonEncode((example['authorisation']! as Map)['snapshot']))
          as Map<String, Object?>;

  /// With something else about the only organisation.
  Map<String, Object?> withGrant(Map<String, Object?> changes) {
    final snapshot = written();
    final grant = (snapshot['grants']! as List).single as Map<String, Object?>;
    return {
      ...snapshot,
      'grants': [
        {...grant, ...changes},
      ],
    };
  }

  Future<OfflineAuthorisationSnapshot> read(
    Object? json, {
    String? from,
    String? by,
    bool isExercise = true,
  }) => OfflineAuthorisationSnapshot.read(
    json,
    keys: ServerKeys(from ?? serverId),
    deviceId: by ?? deviceId,
    isExercise: isExercise,
  );

  Future<Map<String, Object?>> signed(
    Map<String, Object?> snapshot, {
    DeviceEnvelopeSigner? by,
  }) async => {
    'snapshot': snapshot,
    'signature': (await (by ?? server).signatureOf(snapshot)).toJson(),
  };

  test('signs a registration exactly as the server expects it', () async {
    final {'registration': registration, 'signature': signature} =
        example['registration']! as Map<String, Object?>;
    expect(
      (await phone.signatureOf(registration! as Map<String, Object?>)).toJson(),
      signature,
    );
  });

  test('reads what the server signed for this phone', () async {
    final snapshot = await read(example['authorisation']);

    expect(snapshot.deviceId, deviceId);
    expect(snapshot.accountId, 'acc_abeba');
    expect(snapshot.issuedAt, DateTime.utc(2026, 8, 5, 9));
    expect(snapshot.expiresAt, DateTime.utc(2026, 8, 6, 9));
    expect(snapshot.graceEndsAt, DateTime.utc(2026, 8, 9, 9));
    final grant = snapshot.grants.single;
    expect(
      (grant.organisationId, grant.organisationName, grant.role),
      ('org_fire', 'Fire brigade', OrganisationRole.responder),
    );
    expect(grant.regionIds, ['region_addis_bole']);
    // The same after it was stored.
    final again = OfflineAuthorisationSnapshot.fromJson(
      jsonDecode(jsonEncode(snapshot.toJson())) as Map<String, Object?>,
    );
    expect(again.toJson(), snapshot.toJson());
  });

  test('believes only the server, and only for this phone', () async {
    final other = DeviceEnvelopeSigner(MemoryDeviceIdentities(seed: 5));
    final otherId = (await other.identity()).deviceId;
    final changed = written();
    ((changed['grants']! as List).single as Map)['role'] = 'administrator';
    final wrong = {
      'nothing': () => read(null),
      'something else': () => read({'snapshot': 1, 'signature': 2}),
      'another server': () => signed(written(), by: other).then(read),
      'a server that nobody named': () =>
          read(example['authorisation'], from: otherId),
      'a role that was changed on the way': () => read({
        ...example['authorisation']! as Map<String, Object?>,
        'snapshot': changed,
      }),
      'another phone': () => read(example['authorisation'], by: otherId),
      'practice in a version for real use': () =>
          read(example['authorisation'], isExercise: false),
      'a receipt that was signed for something else': () =>
          signed({...written(), 'type': 'message.receipt.v1'}).then(read),
      'half of it': () => signed(written()..remove('graceEndsAt')).then(read),
      'nothing about areas': () =>
          signed(withGrant({'regionIds': null})).then(read),
      'an area that is none': () => signed(
        withGrant({
          'regionIds': ['region_bole', 1],
        }),
      ).then(read),
      'no time': () => signed({...written(), 'expiresAt': 'soon'}).then(read),
    };
    for (final MapEntry(key: what, value: result) in wrong.entries) {
      await expectLater(result(), throwsFormatException, reason: what);
    }
  });

  test('a role that this version does not know allows nothing', () async {
    final snapshot = written();
    final known = (snapshot['grants']! as List).single as Map<String, Object?>;
    snapshot['grants'] = [
      {...known, 'role': 'king'},
      {...known, 'organisationId': 'org_water'},
    ];
    final grants = (await signed(snapshot).then(read)).grants;
    expect(grants.map((grant) => grant.organisationId), ['org_water']);
  });

  group('without internet', () {
    /// The clock of this phone is three days late. That must not matter.
    final receivedAt = DateTime(2026, 8, 2, 12);
    late OfflineAuthorisation authorisation;
    setUp(() async {
      authorisation = OfflineAuthorisation(
        await read(example['authorisation']),
        receivedAt: receivedAt,
        seenAt: receivedAt,
      );
    });

    DateTime after({int hours = 0, int minutes = 0}) =>
        receivedAt.add(Duration(hours: hours, minutes: minutes));

    OrganisationRole? roleAt(
      DateTime at, {
      String organisationId = 'org_fire',
    }) => authorisation.grantFor(organisationId, at: at)?.role;
    bool allows(DateTime at) => roleAt(at) == OrganisationRole.responder;

    test('counts one day, and three days of grace', () {
      for (final (time, status) in [
        (after(), OfflineAuthorisationStatus.active),
        (after(hours: 23, minutes: 59), OfflineAuthorisationStatus.active),
        (after(hours: 24), OfflineAuthorisationStatus.grace),
        (after(hours: 95, minutes: 59), OfflineAuthorisationStatus.grace),
        (after(hours: 96), OfflineAuthorisationStatus.expired),
      ]) {
        expect(authorisation.statusAt(time), status, reason: '$time');
        expect(
          allows(time),
          status != OfflineAuthorisationStatus.expired,
          reason: '$time',
        );
      }
      expect(authorisation.endsAt, after(hours: 96));
    });

    test('allows nothing in another organisation', () {
      expect(roleAt(after()), OrganisationRole.responder);
      expect(roleAt(after(), organisationId: 'org_water'), isNull);
    });

    test('is for the areas of the person, and who leads decides', () {
      OrganisationRoleGrant grant(
        OrganisationRole role, [
        List<String> regionIds = const [],
      ]) => OrganisationRoleGrant(
        organisationId: 'org_fire',
        organisationName: 'Fire brigade',
        role: role,
        regionIds: regionIds,
        expiresAt: after(),
      );

      expect(OrganisationRole.values.where((role) => grant(role).isLeader), [
        OrganisationRole.coordinator,
        OrganisationRole.administrator,
      ]);
      final everywhere = grant(OrganisationRole.volunteer);
      final bole = grant(OrganisationRole.volunteer, ['region_bole']);
      for (final (regionId, isCovered) in [
        (null, true),
        ('region_bole', true),
        ('region_arada', false),
      ]) {
        expect(bole.covers(regionId), isCovered, reason: regionId);
        expect(everywhere.covers(regionId), isTrue, reason: regionId);
      }
    });

    test('a role may end before the grace', () async {
      final snapshot = written();
      ((snapshot['grants']! as List).single as Map)['expiresAt'] =
          '2026-08-05T10:00:00.000Z';
      authorisation = OfflineAuthorisation(
        await signed(snapshot).then(read),
        receivedAt: receivedAt,
        seenAt: receivedAt,
      );
      expect(allows(after(minutes: 59)), isTrue);
      expect(allows(after(hours: 1)), isFalse);
    });

    test('nobody gains time by turning the clock back', () {
      final later = authorisation.seenOn(after(hours: 90));

      expect(
        later.statusAt(after(hours: 1)),
        OfflineAuthorisationStatus.expired,
      );
      // A clock that is put right by a few minutes is nothing special.
      expect(
        later.statusAt(after(hours: 89, minutes: 56)),
        OfflineAuthorisationStatus.grace,
      );
      expect(later.seenOn(after()).seenAt, after(hours: 90));
    });

    test('without an organisation there is nothing', () async {
      final nothing = OfflineAuthorisation(
        await signed({...written(), 'grants': <Object?>[]}).then(read),
        receivedAt: receivedAt,
        seenAt: receivedAt,
      );
      expect(nothing.statusAt(after()), OfflineAuthorisationStatus.none);
    });
  });
}
