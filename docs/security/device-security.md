# Device Security and Offline Authorisation

Day 6 establishes the local security shell for RescueMesh devices.

## Device Identity

- The app generates an Ed25519 key pair from secure random bytes. The `dev_` identifier and the key id are derived from its public key, so a receiver can check that a signed message belongs to the device it names.
- Earlier versions derived both ids from the secret seed. The seed is kept, and the ids change once. Nothing had been signed or registered with the old ones.
- The device id must not be a hardware serial, IMEI, phone number, advertising id, or OS account id.
- Signing seed material is stored through platform secure storage only. Access is serialised, so that two parts of the app cannot create two different keys.
- Public key, fingerprint, and key id can be shared. They are part of every signed message.
- When the public key or its date is missing or damaged, it is made again from the seed and the phone stays the same device. When the seed itself is lost or damaged, the phone becomes a new device, because it could not sign an SOS otherwise.
- Device key rotation creates a new identity and must be treated as a new registration until the backend trusts it.

## Signed Reports

- Every report and SOS is signed with the device key when it is saved. A signature proves the device, not the person.
- Until registration exists, every phone signs as an unregistered guest (`trustLevel` 0).
- Builds that are not production builds sign `exercise: true` and show that on the confirmation.

## The Key of the Coordination Centre

Reports leave a phone only locked, so that the coordination centre alone can open them (decided on 2026-12-30). See "Locked Messages" in `docs/protocol/message-envelope-v1.md`.

- The app holds only the public half, in `AppEnvironmentConfig.centreKey`. With it, anybody can lock a report and nobody can open one.
- **There is no centre yet.** Development, staging, and exercise builds use a test key. The page "Nearby phones" says there that no rescue team gets these reports.
- **A production build has no key.** It says that it cannot pass reports on, and no report leaves the phone. Otherwise a report could be locked with a key that no rescuer has. A test fails when somebody gives the production build the test key.
- The secret half of the test key is not in this repository, and must never be. It is on the computer of the developer. The keys in `docs/protocol/fixtures/` are other ones, and public.
- The real key comes with the first real centre, not before Week 5. Before that, these questions need an answer: who holds the secret half, how a lost or stolen key is replaced, how a phone learns a new key without internet, and how a second organisation gets reports.
- Whoever gets the secret half can open every report that was locked with it, also old ones. The one-time key of each message protects only against somebody who takes the phone.

## The Key of the Server

The server signs the receipts of the coordination centre with an Ed25519 key of its own. It is not the key that opens reports, and the server does not have that one.

- The app believes only one server: the device id in `AppEnvironmentConfig.centreServerId`. Every other server can take a report, but cannot make a phone say "received".
- Development, staging, and exercise builds know the id of the test server. **A production build knows none.** A test fails when somebody gives it the test server.
- The secret half of the test key is on the computer of the developer, not in this repository. The server reads it from `RESCUEMESH_SERVER_KEY_FILE`. Outside of development it does not start without the file.
- In development without that file, the server makes a new key for each run. It takes reports, but phones do not believe its receipts.
- Whoever gets the secret half can confirm reports that nobody has. Changing the key needs a new version of the app until phones can learn keys in another way. That is part of registration.

## Proving the Device to a Phone Nearby

- The device key also signs the key of each connection with another phone. `SessionProver` is the only place that does it. Its text begins with `rescuemesh-session-key-v1:`, so that this signature never fits a report, and a report never fits a connection.
- Seven public keys of Ed25519 fit a signature that anybody can write. `isWeakPublicKey` refuses them, for connections and for reports.
- `trusted_devices` holds which devices a person compared or blocked. A device that an organisation withdrew (`revoked`) is turned away, and the person cannot change that. Nothing sets it before registration exists.
- See `docs/protocol/peer-session-v1.md`.

## Proving the Device to the Server

- The device key also signs each batch of reports that this phone uploads. The signed text begins with the fields of a batch, so this signature never fits a report or a connection.
- It proves which device brings the reports, so that the server can limit or withdraw it. It is no login: everybody can make a new key.
- See `docs/protocol/gateway-batch-v1.md`.

## Local Database Key

- The local database key is 256 random bits, created on first use and kept only in platform secure storage under `rescuemesh.database.key.v1`.
- It is separate from the device signing key, so rotating the device identity does not affect stored reports.
- A new key is never created for an existing database. If the key is lost or damaged, the old storage is put aside for 30 days and new storage is started, so new emergency reports can still be saved. See "Damaged Storage" in `docs/persistence/local-schema.md`.
- If secure storage or SQLCipher is unavailable, reports stay in memory, the app says they are not saved, evidence is refused, and an SOS is shown as not saved with a way to try again. Nothing falls back to unencrypted storage.
- Android backup and device transfer are disabled, because the key does not leave the device and a restored copy could not be opened.

## Settings Of The App

- The choices for the display and the side of the SOS key are kept in platform secure storage too, under `rescuemesh.settings.display` and `rescuemesh.settings.hand`. They are not secret, but they need no second kind of storage there.
- If they cannot be read, the app starts light and with the key on the right. If a choice cannot be kept, it holds until the app closes, and the menu says so. An SOS never waits for them.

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