# Device Security and Offline Authorisation

Day 6 establishes the local security shell for RescueMesh devices.

## Device Identity

- The app generates a local opaque `dev_` identifier from secure random key material.
- The device id must not be a hardware serial, IMEI, phone number, advertising id, or OS account id.
- Signing seed material is stored through platform secure storage only.
- Public key fingerprint and key id can be shared for registration and receipt signing.
- Device key rotation creates a new identity and must be treated as a new registration until the backend trusts it.

## App Lock

Protected organisation data requires device unlock through platform screen lock or biometrics. Guest emergency reporting remains available when protected data is locked.

The app lock model supports:

- `locked`: protected reports and organisation data are hidden.
- `unlocked`: protected data can be viewed until the inactivity timeout.
- `guestOnly`: emergency reporting and public safety guidance only.

Default lock timeout is five minutes in the controller. Product settings may later expose organisation-specific stricter values.

## Offline Authorisation Snapshot

An offline snapshot is a signed, organisation-scoped grant cached on the device after online approval.

Snapshot rules:

- It must include device id, subject id, organisation role grants, expiry, grace end, and signature key id.
- Active snapshots allow protected offline use only for matching organisation and role.
- Grace period allows the app to show a degraded state while connectivity is unavailable, but individual role grants do not extend past their own expiry.
- Revoked grants block offline use immediately after revocation evidence is known locally.
- Expired snapshots must not receive protected sync data or mark authority acknowledgement.

## Registration Shell

The current app shell prepares registration locally and records an exercise snapshot for UI and controller integration. It does not claim backend registration until an online organisation check exists.

Future backend integration must add:

- challenge/response proof of possession for the device key,
- organisation invitation validation,
- device revocation list sync,
- signed offline snapshot issuance,
- audit events for registration, unlock failures, revocation, and snapshot refresh.