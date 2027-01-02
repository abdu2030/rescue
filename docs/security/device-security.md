# Device Security and Offline Authorisation

How a phone proves which device it is, keeps its secrets, and knows what its owner may do without internet.

## Device Identity

- The app generates an Ed25519 key pair from secure random bytes. The `dev_` identifier and the key id are derived from its public key, so a receiver can check that a signed message belongs to the device it names.
- Earlier versions derived both ids from the secret seed. The seed is kept, and the ids change once. Nothing had been signed or registered with the old ones.
- The device id must not be a hardware serial, IMEI, phone number, advertising id, or OS account id.
- Signing seed material is stored through platform secure storage only. Access is serialised, so that two parts of the app cannot create two different keys.
- Public key, fingerprint, and key id can be shared. They are part of every signed message.
- When the public key or its date is missing or damaged, it is made again from the seed and the phone stays the same device. When the seed itself is lost or damaged, the phone becomes a new device, because it could not sign an SOS otherwise.
- A new device key makes a new device, which must register again. The app makes one only when somebody signs in, and the old one was blocked or belongs to somebody else.

## Signed Reports

- Every report and SOS is signed with the device key when it is saved. A signature proves the device, not the person.
- Every phone signs as a guest (`trustLevel` 0), also when somebody is signed in. Other phones cannot check more yet.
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

- The app believes the server whose device id is built in (`AppEnvironmentConfig.centreServerId`), and up to four others that this one named. `ServerKeys` in `lib/core/security` holds them, for receipts, accounts, organisations, and public records alike. Every other server can take a report, but cannot make a phone say "received".
- Only the built-in key can name others. So whoever steals a second key cannot add a third one, and the built-in key can take the stolen one back. See "Another Server Key" in `docs/protocol/public-records-v1.md`.
- Development, staging, and exercise builds know the id of the test server. **A production build knows none.** A test fails when somebody gives it the test server.
- The secret half of the test key is on the computer of the developer, not in this repository. The server reads it from `RESCUEMESH_SERVER_KEY_FILE`. Outside of development it does not start without the file.
- In development without that file, the server makes a new key for each run. It takes reports, but phones do not believe its receipts.
- Whoever gets the secret half of the built-in key can confirm reports that nobody has, and invent alerts and server keys. Taking it back needs a new version of the app. So the built-in key should stay offline later, and a second one should do the daily work.

## Proving the Device to a Phone Nearby

- The device key also signs the key of each connection with another phone. `SessionProver` is the only place that does it. Its text begins with `rescuemesh-session-key-v1:`, so that this signature never fits a report, and a report never fits a connection.
- Seven public keys of Ed25519 fit a signature that anybody can write. `isWeakPublicKey` refuses them, for connections and for reports.
- `trusted_devices` holds which devices a person compared or blocked. A device that an organisation blocked is in `public_records`, as the server signed it. It counts as the phone of a guest, whatever the person decided, and its SOS still travels.
- See `docs/protocol/peer-session-v1.md`.

## Proving the Device to the Server

- The device key also signs each batch of reports that this phone uploads. The signed text begins with the fields of a batch, so this signature never fits a report or a connection.
- It proves which device brings the reports, so that the server can limit how much comes from it. It is no login: everybody can make a new key, and guests upload too.
- See `docs/protocol/gateway-batch-v1.md`.

## Local Database Key

- The local database key is 256 random bits, created on first use and kept only in platform secure storage under `rescuemesh.database.key.v1`.
- It is separate from the device signing key, so rotating the device identity does not affect stored reports.
- A new key is never created for an existing database. If the key is lost or damaged, the old storage is put aside for 30 days and new storage is started, so new emergency reports can still be saved. See "Damaged Storage" in `docs/persistence/local-schema.md`.
- The app without a screen reads the key in the same way. After a restart of the phone that works only when the person has unlocked it once, so before that nothing is sent.
- If secure storage or SQLCipher is unavailable, reports stay in memory, the app says they are not saved, evidence is refused, and an SOS is shown as not saved with a way to try again. Nothing falls back to unencrypted storage.
- Android backup and device transfer are disabled, because the key does not leave the device and a restored copy could not be opened.

## Settings Of The App

- The choices for the display and the side of the SOS key are kept in platform secure storage too, under `rescuemesh.settings.display` and `rescuemesh.settings.hand`. They are not secret, but they need no second kind of storage there.
- `rescuemesh.settings.sosPosition` says what an SOS tells about the position: `exact`, `roughly`, or `none`. An SOS waits for it, so that nobody who chose `none` gives a position because the phone was slow. The app never stores a position there.
- If they cannot be read, the app starts light and with the key on the right. If a choice cannot be kept, it holds until the app closes, and the menu says so. An SOS never waits for them.

## Accounts and Registration

People who help an organisation sign in, and their phone proves its device key to the server. See `docs/protocol/accounts-and-devices-v1.md` for the whole contract.

- The device key signs a challenge of the server. What it signs names its type, `device.registration.v1`, so this signature never fits a report, a batch, or a connection.
- The phone keeps the secret of the session, the e-mail address, the name of the phone, and the signed snapshot in platform secure storage under `rescuemesh.account.v1`. `rescuemesh.account.blocked` says that this phone was blocked. The password is kept nowhere.
- What cannot be read there is no account. The person signs in again.
- The server stores passwords with scrypt, and of sessions, invitations, and challenges only a hash. So a stolen copy of its storage opens no session.
- A phone that learns that it was blocked deletes its account and goes on as the phone of a guest. It keeps its key, so that an SOS on its way can still be ended. SOS and reports are taken from it as from everybody.
- Signing out keeps the device key. The server still knows to whom the device belonged.
- Only an answer in the form of the server signs somebody out or blocks a phone. A sign-in page of a Wi-Fi network cannot do it.

## App Lock

What an organisation shares is shown only after the phone was unlocked in the app, with the fingerprint, face, or screen lock of the phone. Now these are the pages "Access for organisations", "Sending and updates", and "Emergencies" with everything behind it. SOS, reports, and safety texts are never behind this lock.

- The app is locked after each start. Signing in with the password unlocks it.
- It locks again when the app was away for five minutes or longer, and when the clock went back while it was away. While somebody uses it, it stays open.
- When it locks while somebody writes, the page is covered and the text stays. After signing out it is gone.
- A phone without a screen lock cannot unlock. The page says how to set one. Everything else goes on working.
- Signing out is possible while it is locked, because it only takes something away.
- "My reports" is not behind this lock, see `docs/security/initial-threat-model.md`.

## Offline Authorisation Snapshot

The server signs which roles a person has, and how long this phone may go on without internet.

- `OfflineAuthorisationSnapshot.read` is the only way to get one from the server. It checks the signature, the server that is built in, the device, and exercise or real use.
- `active` for a day, `grace` for three more, then `expired`. In its grace it still allows the same, and the page asks for internet. A role never lasts longer than its own end.
- Each grant also has `regionIds`, the areas that the person is limited to. The phone needs them, because each command must name one. See `docs/protocol/synchronisation-v1.md`.
- `OfflineAuthorisation.allows` needs the organisation and the role. A role in one organisation says nothing about another one.
- The phone counts the time since the snapshot arrived, and remembers the latest time that it saw. A clock that was turned back ends the snapshot, see the contract. An expired one is renewed as soon as there is internet, also when the last one is not an hour old.
- An expired snapshot must not show protected data, receive any, or confirm anything in the name of an organisation.

## What Is Missing

- A phone without internet does not learn that another one was blocked. Phones do not pass that on yet.
- A second factor, a new password, and the way back after a forgotten one.
- Every phone still signs its reports as a guest (`trustLevel` 0), also when somebody is signed in, because no other phone could check more.
