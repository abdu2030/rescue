import '../protocol/message_envelope.dart';
import 'envelope_signing.dart';
import 'server_keys.dart';

enum OfflineAuthorisationStatus {
  /// The person belongs to no organisation.
  none,
  active,

  /// It ended, but the phone had no internet since then.
  grace,
  expired,
}

/// What somebody may do for an organisation.
enum OrganisationRole { volunteer, responder, coordinator, administrator }

class OrganisationRoleGrant {
  const OrganisationRoleGrant({
    required this.organisationId,
    required this.organisationName,
    required this.role,
    required this.regionIds,
    required this.expiresAt,
  });

  final String organisationId;
  final String organisationName;
  final OrganisationRole role;

  /// The areas that the person is limited to. None means everywhere. Each
  /// command must name one of them, see `docs/protocol/synchronisation-v1.md`.
  final List<String> regionIds;

  /// On the clock of the server.
  final DateTime expiresAt;

  /// Who may tell others what to do, and decide.
  bool get isLeader =>
      role == OrganisationRole.coordinator ||
      role == OrganisationRole.administrator;

  /// What is for the whole organisation is for everybody in it.
  bool covers(String? regionId) =>
      regionId == null || regionIds.isEmpty || regionIds.contains(regionId);
}

/// What the server allows this phone without internet, until a certain time.
class OfflineAuthorisationSnapshot {
  const OfflineAuthorisationSnapshot({
    required this.snapshotId,
    required this.deviceId,
    required this.accountId,
    required this.issuedAt,
    required this.expiresAt,
    required this.graceEndsAt,
    required this.grants,
  });

  static const type = 'authorisation.snapshot.v1';

  final String snapshotId;
  final String deviceId;
  final String accountId;

  /// These times are on the clock of the server.
  final DateTime issuedAt;
  final DateTime expiresAt;
  final DateTime graceEndsAt;
  final List<OrganisationRoleGrant> grants;

  /// Throws a [FormatException] unless a server of [keys] signed exactly this for
  /// the device [deviceId]. A certificate alone is not enough, because
  /// whoever controls the address could otherwise make anybody a responder.
  static Future<OfflineAuthorisationSnapshot> read(
    Object? json, {
    required ServerKeys keys,
    required String deviceId,
    required bool isExercise,
  }) async {
    if (json case {
      'snapshot': final Map<String, Object?> snapshot,
      'signature': final Object? signature,
    }) {
      final signer = await signerOf(
        snapshot,
        EnvelopeSignature.fromJson(signature),
      );
      if (keys.believes(signer) &&
          snapshot['type'] == type &&
          snapshot['deviceId'] == deviceId &&
          snapshot['exercise'] == isExercise) {
        return OfflineAuthorisationSnapshot.fromJson(snapshot);
      }
    }
    throw const FormatException('This is no authorisation for this phone.');
  }

  /// Without a check. Only for what this phone checked and stored itself.
  factory OfflineAuthorisationSnapshot.fromJson(Map<String, Object?> json) {
    if (json case {
      'snapshotId': final String snapshotId,
      'deviceId': final String deviceId,
      'accountId': final String accountId,
      'issuedAt': final String issuedAt,
      'expiresAt': final String expiresAt,
      'graceEndsAt': final String graceEndsAt,
      'grants': final List<Object?> grants,
    }) {
      return OfflineAuthorisationSnapshot(
        snapshotId: snapshotId,
        deviceId: deviceId,
        accountId: accountId,
        issuedAt: DateTime.parse(issuedAt).toUtc(),
        expiresAt: DateTime.parse(expiresAt).toUtc(),
        graceEndsAt: DateTime.parse(graceEndsAt).toUtc(),
        grants: List.unmodifiable([
          for (final grant in grants) ?_grantIn(grant),
        ]),
      );
    }
    throw const FormatException('The authorisation is malformed.');
  }

  Map<String, Object?> toJson() => {
    'snapshotId': snapshotId,
    'deviceId': deviceId,
    'accountId': accountId,
    'issuedAt': issuedAt.toIso8601String(),
    'expiresAt': expiresAt.toIso8601String(),
    'graceEndsAt': graceEndsAt.toIso8601String(),
    'grants': [
      for (final grant in grants)
        {
          'organisationId': grant.organisationId,
          'organisationName': grant.organisationName,
          'role': grant.role.name,
          'regionIds': grant.regionIds,
          'expiresAt': grant.expiresAt.toIso8601String(),
        },
    ],
  };

  /// Null for a role that this version does not know. It cannot say what somebody
  /// with it may do, so that is nothing.
  static OrganisationRoleGrant? _grantIn(Object? json) => switch (json) {
    {
      'organisationId': final String organisationId,
      'organisationName': final String organisationName,
      'role': final String role,
      'regionIds': final List<Object?> regionIds,
      'expiresAt': final String expiresAt,
    } =>
      switch (OrganisationRole.values.asNameMap()[role]) {
        final role? => OrganisationRoleGrant(
          organisationId: organisationId,
          organisationName: organisationName,
          role: role,
          regionIds: List.unmodifiable([
            for (final regionId in regionIds)
              regionId is String
                  ? regionId
                  : throw const FormatException('An area is malformed.'),
          ]),
          expiresAt: DateTime.parse(expiresAt).toUtc(),
        ),
        null => null,
      },
    _ => throw const FormatException('The authorisation is malformed.'),
  };
}

/// An authorisation as this phone keeps it.
///
/// Clocks of phones are often wrong. So this counts how long the phone has had
/// it, and never compares its clock with that of the server.
class OfflineAuthorisation {
  const OfflineAuthorisation(
    this.snapshot, {
    required this.receivedAt,
    required this.seenAt,
  });

  /// How far a clock may be put right without a doubt.
  static const _tolerance = Duration(minutes: 5);

  final OfflineAuthorisationSnapshot snapshot;

  /// On the clock of this phone, as [seenAt].
  final DateTime receivedAt;

  /// The latest time that the clock showed since then.
  final DateTime seenAt;

  /// The same after the clock went on.
  OfflineAuthorisation seenOn(DateTime now) => OfflineAuthorisation(
    snapshot,
    receivedAt: receivedAt,
    seenAt: now.isAfter(seenAt) ? now : seenAt,
  );

  /// Null when somebody turned the clock back. Otherwise a stolen phone could
  /// stay in the last hour for ever.
  DateTime? _serverTimeAt(DateTime now) {
    if (now.isBefore(seenAt.subtract(_tolerance))) return null;
    final age = now.difference(receivedAt);
    return snapshot.issuedAt.add(age.isNegative ? Duration.zero : age);
  }

  OfflineAuthorisationStatus statusAt(DateTime now) {
    if (snapshot.grants.isEmpty) return OfflineAuthorisationStatus.none;
    return switch (_serverTimeAt(now)) {
      final time? when time.isBefore(snapshot.expiresAt) =>
        OfflineAuthorisationStatus.active,
      final time? when time.isBefore(snapshot.graceEndsAt) =>
        OfflineAuthorisationStatus.grace,
      _ => OfflineAuthorisationStatus.expired,
    };
  }

  /// When the phone needs internet at the latest, on its own clock.
  DateTime get endsAt =>
      receivedAt.add(snapshot.graceEndsAt.difference(snapshot.issuedAt));

  /// What the person may do in this organisation. Null for nothing, and when the
  /// time without internet is over.
  OrganisationRoleGrant? grantFor(
    String organisationId, {
    required DateTime at,
  }) {
    final time = _serverTimeAt(at);
    if (time == null || !time.isBefore(snapshot.graceEndsAt)) return null;
    for (final grant in snapshot.grants) {
      if (grant.organisationId == organisationId &&
          time.isBefore(grant.expiresAt)) {
        return grant;
      }
    }
    return null;
  }
}
