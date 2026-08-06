enum OfflineAuthorisationStatus { none, active, grace, expired, revoked }

class OrganisationRoleGrant {
  const OrganisationRoleGrant({
    required this.organisationId,
    required this.role,
    required this.issuedAt,
    required this.expiresAt,
    this.revokedAt,
  });

  final String organisationId;
  final String role;
  final DateTime issuedAt;
  final DateTime expiresAt;
  final DateTime? revokedAt;

  bool get isRevoked => revokedAt != null;
}

class OfflineAuthorisationSnapshot {
  const OfflineAuthorisationSnapshot({
    required this.snapshotId,
    required this.deviceId,
    required this.subjectId,
    required this.issuedAt,
    required this.expiresAt,
    required this.graceEndsAt,
    required this.grants,
    required this.signatureKeyId,
  });

  final String snapshotId;
  final String deviceId;
  final String subjectId;
  final DateTime issuedAt;
  final DateTime expiresAt;
  final DateTime graceEndsAt;
  final List<OrganisationRoleGrant> grants;
  final String signatureKeyId;

  OfflineAuthorisationStatus statusAt(DateTime now) {
    final instant = now.toUtc();
    if (grants.isEmpty) return OfflineAuthorisationStatus.none;
    if (grants.every((grant) => grant.isRevoked)) {
      return OfflineAuthorisationStatus.revoked;
    }
    if (instant.isBefore(expiresAt)) return OfflineAuthorisationStatus.active;
    if (instant.isBefore(graceEndsAt)) return OfflineAuthorisationStatus.grace;
    return OfflineAuthorisationStatus.expired;
  }

  bool allows({
    required String organisationId,
    required String role,
    required DateTime at,
  }) {
    final status = statusAt(at);
    if (status != OfflineAuthorisationStatus.active &&
        status != OfflineAuthorisationStatus.grace) {
      return false;
    }

    final instant = at.toUtc();
    return grants.any(
      (grant) =>
          !grant.isRevoked &&
          grant.organisationId == organisationId &&
          grant.role == role &&
          instant.isBefore(grant.expiresAt),
    );
  }
}

class OfflineAuthorisationPolicy {
  const OfflineAuthorisationPolicy({
    this.defaultGracePeriod = const Duration(hours: 24),
  });

  final Duration defaultGracePeriod;

  OfflineAuthorisationSnapshot issueSnapshot({
    required String snapshotId,
    required String deviceId,
    required String subjectId,
    required DateTime issuedAt,
    required Duration validity,
    required List<OrganisationRoleGrant> grants,
    required String signatureKeyId,
  }) {
    final issued = issuedAt.toUtc();
    final expires = issued.add(validity);

    return OfflineAuthorisationSnapshot(
      snapshotId: snapshotId,
      deviceId: deviceId,
      subjectId: subjectId,
      issuedAt: issued,
      expiresAt: expires,
      graceEndsAt: expires.add(defaultGracePeriod),
      grants: List.unmodifiable(grants),
      signatureKeyId: signatureKeyId,
    );
  }
}
