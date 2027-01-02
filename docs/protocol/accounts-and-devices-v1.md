# Accounts and Devices v1

People who help an organisation sign in, and their phones are registered. The server then knows which device belongs to whom, and signs what the phone may do without internet. A lost phone can be blocked.

**Nobody needs an account for an SOS or a report.** Neither the app nor the server asks for one there.

The rules are implemented twice: in `backend/src/accounts/`, and in `lib/features/account/` with `lib/core/security/offline_authorisation.dart`. Both read `docs/protocol/fixtures/device-registration.v1.json` in their tests.

## How an Account Begins

There is no public sign-up. An account needs an invitation.

1. Whoever runs the server makes an organisation: `npm run organisation -- "Name" admin@example.org [org_id]`. The command prints an invitation for its first administrator. There is no address for this step.
2. An administrator invites others by e-mail address and role. The server sends no mail. The administrator passes the code on.
3. The person types the code, the address, and a password in the app. That makes the account and signs in.

An invitation:

- has 12 letters and digits, as `XXXX-XXXX-XXXX`, without those that look or sound alike. Small letters and spaces do not matter.
- works once, for seven days, and only for the address and role that it was made for.
- is replaced by the next one for the same address and organisation.
- adds an organisation, or changes the role, when the address has an account already. Then the password must be the one of that account. The last administrator of an organisation cannot get a lower role in this way.

The roles are `volunteer`, `responder`, `coordinator`, and `administrator`. A person can have another role in every organisation.

## Passwords

- 12 to 128 characters, at least 5 different ones, without the name in the address and without "rescuemesh". There are no rules about digits and signs.
- Stored with scrypt (N = 2^15, r = 8, p = 3) and a salt of their own.
- Ten tries for each address in 15 minutes, then `busy`. An address without an account behaves in the same way and takes the same time, so nobody learns who has one.
- The app never stores a password.

## Sessions

Signing in gives a random secret of 256 bits. The phone sends it as `Authorization: Bearer …`. The server stores only its hash.

| Session | Ends when unused | Ends at the latest |
| --- | --- | --- |
| On a phone that proved its key | After 30 days | After 90 days |
| Everywhere else | After 1 hour | After 12 hours |

Inviting, changing the areas of a member, removing a member, and blocking a phone need a password that was typed in the last 10 minutes. Otherwise the answer is `passwordNeeded`, and `confirm` takes the password again.

## Registering a Phone

The phone asks for a challenge, and signs it together with what it says about itself:

```json
{
  "registration": {
    "type": "device.registration.v1",
    "challenge": "<the secret that the server gave a moment ago>",
    "label": "My phone",
    "platform": "android",
    "appVersion": "0.1.0",
    "capabilities": { "type": "session.capabilities.v1", "…": "…" }
  },
  "signature": { "algorithm": "ed25519", "keyId": "…", "publicKey": "…", "value": "…" }
}
```

- `signature` is made with the device key over the canonical JSON of `registration`. The `type` inside keeps it from fitting a report, a batch, or a connection.
- A challenge counts for five minutes, for one session, and for one try. So an old registration is worth nothing.
- `label` is what the person calls the phone, with 40 characters at most and no invisible ones. The app never sends the name or the model from the system.
- `platform` is `android` or `ios`. `capabilities` are those of `peer-session-v1.md` without battery and space, because these two change all the time.
- There is no hardware number in it, and there must never be one.

| The device | What happens |
| --- | --- |
| Is new, or signed out | It belongs to this account now |
| Is active for the same account | It is registered again, with the new label |
| Is active for another account | `otherAccount`. Otherwise a thief could take a phone out of the list of its owner |
| Was blocked | `deviceRevoked`, always |
| Would be the eleventh active one of this account | `tooManyDevices` |

After `otherAccount` and `deviceRevoked` the app makes a new device key and registers once more. Only somebody who signs in with a password gets that far. The phone is a new device then, and the old one stays on the list where it was.

## What a Phone May Do Without Internet

The answer to a registration, and to `GET /api/mobile/authorisation`, is signed with the key of the server:

```json
{
  "snapshot": {
    "type": "authorisation.snapshot.v1",
    "snapshotId": "snap_…",
    "deviceId": "dev_…",
    "accountId": "acc_…",
    "exercise": true,
    "issuedAt": "2026-08-05T09:00:00.000Z",
    "expiresAt": "2026-08-06T09:00:00.000Z",
    "graceEndsAt": "2026-08-09T09:00:00.000Z",
    "grants": [
      {
        "organisationId": "org_fire",
        "organisationName": "Fire brigade",
        "role": "responder",
        "regionIds": ["region_addis_bole"],
        "expiresAt": "2026-08-09T09:00:00.000Z"
      }
    ]
  },
  "signature": { "…": "…" }
}
```

- It is `active` for a day, and then in its `grace` for three more. The server can change the grace from 0 to 720 hours. After that it has `expired`, and allows nothing.
- The app believes it only from the server that is built in (`AppEnvironmentConfig.centreServerId`), for its own device id, and for the same kind of use (`exercise`).
- **The phone never compares its clock with that of the server**, because clocks of phones are often wrong. It counts the time since the snapshot arrived.
- The phone remembers the latest time that it saw. When its clock is more than five minutes before that, the snapshot has expired until the internet is back. So nobody gains time by turning the clock back.
- `regionIds` are the areas that the member is limited to, see [Areas](synchronisation-v1.md#areas). Empty means the whole organisation.
- A role that the app does not know allows nothing, and the other grants still count.
- The app asks for a new one when it is opened or comes back, once an hour at most. When the snapshot has expired, it asks at once. So a clock that was ahead and is right again costs nothing once there is internet.

## Signing Out, and Blocking a Phone

| State | Meaning |
| --- | --- |
| `active` | Somebody is signed in |
| `signedOut` | The person signed out. The phone stays on their list, and can still be blocked |
| `revoked` | Blocked for good. This key never belongs to an account again |

- The owner can block their phones, with the reason `lost`, `stolen`, or `replaced`. An administrator can block the phones of the members of their organisation. For everybody else the phone does not exist (`notFound`).
- From then on the server answers `deviceRevoked` to every session of the phone, and gives it nothing any more.
- **Every other phone learns it too**, as soon as it asks for the public records: the server publishes the id of the blocked phone in the same transaction, without a name or a reason. See "Blocked Phones" in `public-records-v1.md`.
- The phone learns it with its next question. It then deletes the account and what it may do. Whoever holds it is a guest like everybody.
- **Blocking takes every right of a member, and never an SOS or a report.** The server takes them from a blocked phone as from every guest. They are signed as a guest and claim nothing, and everybody can make a new key at any time, so a refusal would stop no attacker. It would stop somebody who found their phone again, or who bought it, and who may never learn why nobody comes. What claims a higher level than a guest must be refused with a blocked key, as soon as there is something like that. Other phones do the same: they still connect to it, and carry what it wrote as a guest. AUTH-004 can be read more strictly. Then an SOS could stop at a phone that was blocked by mistake.
- Without internet the phone goes on until its snapshot expires, four days at most. That is the price of working without internet.
- Signing out works without internet too. Then the server does not know it, and the app says so and advises to block the phone from another one.

## Addresses

| Address | Who | What |
| --- | --- | --- |
| `POST /api/mobile/account/join` | Everybody | `{email, password, invitation}` → `{session, accountId}` |
| `POST /api/mobile/account/sign-in` | Everybody | `{email, password}` → `{session, accountId}` |
| `POST /api/mobile/account/confirm` | Signed in | `{password}` → 204 |
| `POST /api/mobile/account/sign-out` | Signed in | 204 |
| `POST /api/mobile/devices/challenge` | Signed in | `{challenge}` |
| `POST /api/mobile/devices/register` | Signed in | A signed registration → a signed snapshot |
| `GET /api/mobile/devices` | Signed in | `{devices: […]}`, the own ones |
| `POST /api/mobile/devices/:id/revoke` | Signed in, new password | `{reason}` → 204 |
| `GET /api/mobile/authorisation` | A registered phone | A signed snapshot |
| `GET /api/mobile/reference` | Everybody | What the server tells everybody, see `public-records-v1.md` |
| `POST /api/mobile/sync/push` | A registered phone | Commands for its organisations, see `synchronisation-v1.md` |
| `GET /api/mobile/sync/pull` | A registered phone | What is new in one of them |
| `POST /api/organisations/:id/invitations` | Administrator, new password | `{email, role}` → `{code, expiresAt}` |
| `GET /api/organisations/:id/members` | Administrator | `{members: […]}` |
| `PUT /api/organisations/:id/members/:accountId/regions` | Administrator, new password | `{regionIds}`, 20 at most and each one once → 204. Empty for the whole organisation |
| `DELETE /api/organisations/:id/members/:accountId` | Administrator, new password | 204. Not for the last administrator |
| `GET /api/organisations/:id/devices` | Administrator | `{devices: […]}` of all members |

Every other address needs a session, and a new one gets this rule by itself. A test looks for all addresses and fails when one is open that is not in the list above. All answers say `Cache-Control: no-store`.

An unknown field makes a request invalid.

## Refusals

```json
{ "type": "refusal.v1", "reason": "wrongCredentials" }
```

| Status | Reasons |
| --- | --- |
| 400 | `notValid` |
| 401 | `signInNeeded`, `wrongCredentials` |
| 403 | `passwordNeeded`, `wrongInvitation`, `notAllowed`, `deviceRevoked`, `notRegistered`, `notProven` |
| 404 | `notFound` |
| 409 | `otherAccount`, `tooManyDevices`, `lastAdministrator` |
| 422 | `weakPassword` |
| 429 | `busy`, with `Retry-After` |

**The app acts only on this form, never on the status alone.** In many networks a sign-in page answers in place of the server, also with 401 or 403. Such a page must never sign anybody out or block a phone. For everything else the app says that something else answered.

When no answer comes, the server may have done it nevertheless. An invitation can be used up in this way. When the person tries again, the app signs in with the same password.

## What the Server Writes Down

`audit_events` in `accounts.sqlite` has one line for each: organisation made, invitation made and accepted, account made, sign-in, wrong password, device registered, signed out and blocked, authorisation given, areas of a member changed, member removed, and public record published and removed. Commands of members are there too, see `synchronisation-v1.md`. It names who did it by account id, and when. Triggers refuse to change or delete a line. It has no e-mail addresses: not of a person who was only invited, and not one that somebody typed and that has no account.

## Fixture

`device-registration.v1.json` holds a signed registration and the signed answer of the server at the time `at`. The keys are made from their labels as in the other fixtures. They are public and must never be trusted outside tests.

## Known Limits

- **Without internet, other phones do not learn that a phone was blocked.** The record is signed and could travel from phone to phone, and nothing passes it on yet.
- There is no second factor, no way back after a forgotten password, no change of a password, and no check that an e-mail address is real. All of them are needed before real use.
- Nobody can read the audit list over the internet, and nothing deletes accounts, devices, or audit lines. A schedule must be set with the organisation before real use.
- Whoever knows an address can use up its ten tries. Phones that are signed in go on working. Limits for each internet address belong in front of the server.
- An administrator of any organisation of a person can block their phone for all organisations.
- Someone who is signed in cannot use a second invitation on this phone before signing out.
- After a new device key, a report that was signed with the old one cannot be corrected or cancelled. The app makes one only when somebody signs in on a phone that was blocked, or that belongs to somebody else.
- Whoever reads reports later must see that the phone of a report was blocked, and since when. The server knows it, and there is no screen for reports yet.
- The app shows the roles, and nothing in the app depends on them yet. The server uses them for `synchronisation-v1.md`. Shared incidents follow there.
- Managing members needs the addresses above. The app and the web page have no screens for it yet.
- A production build knows no server that it could believe, so it has no account page.
