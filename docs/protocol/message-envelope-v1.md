# Versioned Message Envelope Protocol v1.1

This is the baseline contract for RescueMesh messages that may be stored locally, relayed over mesh transport, submitted to the backend, or acknowledged by authorised operators.

The envelope is metadata around an opaque payload. The payload can evolve independently, but every relayable message must carry the same safety-critical envelope fields.

The rules are implemented twice, in `lib/core/protocol/` with `lib/core/security/envelope_signing.dart` and in `backend/src/protocol/message-envelope.ts`. Both read the same fixtures in their tests.

## Changes from v1

No v1 message ever left a phone, so v1 is not accepted any more.

- `hopLimit` is signed once and never changes. Relays count in `hopsMade`, which is not signed. In v1 the first relay changed a signed field and so broke the signature.
- The signature covers every field except `signature` and `hopsMade`. The list `signedFields` is gone, because a list that the sender supplies can leave fields out.
- `signature.publicKey` was added, and device and key ids are derived from that key.
- `trustLevel` and `exercise` were added. Both are signed.
- The states `uploaded` and `cancelled` were added.
- `receipt` was removed. A receipt is a statement by somebody else, so it needs its own signature.
- Numbers must be whole numbers.
- A compact form for radio and QR was added.

## Goals

- Keep delivery and receipt states truthful.
- Make relay decisions deterministic while devices are offline.
- Bind payload bytes to a stable hash before signing or relaying.
- Let any phone check a message without a connection and without knowing the sender.
- Support future encryption without changing feature UI code.
- Prevent cross-organisation and cross-environment leakage by making audience scope explicit.

## Canonical Envelope Fields

| Field | Required | Description |
| --- | --- | --- |
| `schemaVersion` | Yes | Literal `rescuemesh.message-envelope.v1.1`. Unknown versions must be rejected unless explicitly migrated. |
| `envelopeId` | Yes | Unique id for this wrapped message instance. Recommended prefix: `env_`. |
| `messageId` | Yes | Stable logical message id across retries and relays. Recommended prefix: `msg_`. |
| `createdAt` | Yes | UTC ISO-8601 creation time with three decimals, such as `2026-08-05T08:00:00.000Z`. |
| `expiresAt` | Yes | UTC ISO-8601 expiry. Expired messages must not be newly relayed. |
| `logicalClock` | Yes | `{ nodeId, counter, sessionId? }`. Used for deterministic ordering when wall clocks disagree. |
| `priority` | Yes | One of `critical`, `urgent`, `normal`, or `low`. Priority affects queue order, not truthfulness. |
| `trustLevel` | Yes | What the sender says about themself, `0` to `4`. Every receiver checks it. |
| `exercise` | Yes | `true` for practice. Such a message must never be shown or counted as a real emergency. |
| `audience` | Yes | Scope that may decrypt, process, or display the message. |
| `hopLimit` | Yes | Relay budget chosen by the creator, `0` to `32`. Never changed on the way. |
| `payloadType` | Yes | Versioned payload family such as `incident.report.created.v1`. |
| `payloadHash` | Yes | Hash over canonical payload bytes. |
| `encryption` | Yes | Encryption metadata. `mode: none` is allowed only for public payloads. |
| `signature` | Yes | Ed25519 signature over all fields above. Not part of its own input. |
| `hopsMade` | Yes | How often this copy was passed on. Not signed. |

Any other field makes the message invalid.

## Identifiers

Identifiers are opaque ASCII tokens and must not embed names, phone numbers, exact location, or organisation secrets.

Recommended prefixes:

- `env_` for envelope ids.
- `msg_` for logical message ids.
- `org_` for organisation ids.
- `inc_` for incident ids.
- `rev_` for revision ids.
- `dev_` for device or node ids.
- `key_` for public key references.

### Report Code

People can read a report to each other as a code such as `K7M-4QX`. It is calculated from the incident id, so every phone that carries the report shows the same one: take the first six bytes of `sha256(incidentId)`, each modulo 32, as an index into `23456789ABCDEFGHJKLMNPQRSTUVWXYZ`. The alphabet leaves out `0`, `O`, `1`, and `I`. The code helps to find a report. It is not unique and proves nothing.

## Logical Clock

`logicalClock.counter` is a non-negative integer owned by `logicalClock.nodeId`. It increments whenever a node creates a new envelope. Wall-clock timestamps can be wrong in offline disasters, so queue ordering should sort by:

1. priority,
2. expiry,
3. logical clock counter,
4. envelope id.

## Priority

| Priority | Use |
| --- | --- |
| `critical` | Immediate life-safety report or evacuation alert. |
| `urgent` | Operationally important incident or responder update. |
| `normal` | Routine coordination or report status update. |
| `low` | Diagnostics, background sync, or non-urgent metadata. |

Priority never upgrades a delivery state. A `critical` report is still only `queued` until a durable relay or acknowledgement event exists.

## Audience

Audience types:

- `public`: safe for unauthenticated display. Must use `encryption.mode: none`.
- `guest`: scoped to a local guest draft or follow-up token.
- `organisation`: scoped to an organisation and optional roles, incident id, and region id.
- `incident`: scoped to one incident and authorised organisation roles.
- `device`: scoped to one recipient node/device.

Audience checks must include environment and organisation scope before display or processing.

## Expiry and Hop Limit

- `expiresAt` prevents stale reports and old public alerts from circulating indefinitely.
- `hopLimit` is set once by the creator. Reports and SOS use `7`.
- Every relay hands on a copy with `hopsMade` raised by one. A message with `hopsMade >= hopLimit` may be retained locally but must not be relayed again.
- `hopsMade` can be lowered by a dishonest relay, because it is not signed. Expiry, duplicate checks by `messageId`, and quotas per phone limit what that achieves. It can never raise the limit.
- Reports and SOS expire after 72 hours.
- Expiry does not delete audit history. It only stops new relay attempts.

## Trust Levels

| Level | Who | May create | Shown as |
| --- | --- | --- | --- |
| 0 | Guest. The key was made on the phone and never registered. | SOS and reports. Starting limits: 3 open SOS and 5 reports in 24 hours. | Unverified sender |
| 1 | Registered citizen | Also witnesses and family messages | Registered sender |
| 2 | Verified volunteer | Also availability and accepted runs | Volunteer, with organisation |
| 3 | Responder or coordinator | Also task updates, hazards, and assignments | Role and organisation |
| 4 | Organisation or server key | Also alerts, revocations, drop points, and receipts | Official or organisation |

The level is only a claim. A receiver that cannot prove a higher level treats the sender as level 0. Until registration exists, the app signs everything with level 0.

The limits apply where messages are accepted from other phones. They never stop a person from saving a report on their own phone.

## Payload Hash

Payloads and signing inputs use `json-c14n-v1` canonicalization:

- object keys sorted lexicographically,
- arrays keep order,
- no insignificant whitespace,
- strings encoded as UTF-8 JSON,
- numbers are whole numbers up to 2^53 - 1. Programming languages write fractions differently, so a position is stored as `latitudeE7`.

`payloadHash.value` is base64url-encoded SHA-256 of the canonical payload bytes.

## Signature

- `algorithm`: `ed25519`.
- `keyId`: `key_<device id>_ed25519_<16 characters>`.
- `publicKey`: unpadded base64url public key.
- `value`: unpadded base64url signature over the canonical envelope without `signature` and `hopsMade`.

The ids come from `f`, the lowercase hex SHA-256 of the public key bytes: the device id is `dev_` plus characters 0 to 23, and the key id ends with characters 24 to 39. A receiver calculates both and rejects the message when `keyId` or `logicalClock.nodeId` differ.

A valid signature means that the message is unchanged and comes from that device. It does not say who the person is or that the report is true.

## Encryption Metadata

Supported modes:

- `none`: public payloads only.
- `xchacha20-poly1305`: preferred future local/mesh payload encryption.
- `aes-256-gcm`: allowed for backend-managed integrations.

A phone that wrote a private message but has no key for its recipients yet stores it with `mode: unsealed`. That mode exists only in the encrypted outbox of that phone. The app refuses to pass such a message on, and the backend rejects it. Once a recipient key is available, the phone encrypts the payload and signs a new envelope with a new `envelopeId` and the same `messageId`.

Encrypted messages must include `keyId`, `nonce`, and at least one recipient descriptor. Never put plaintext secrets in encryption metadata.

## Receipt States

Receipt state is local evidence about a message, not a promise that help is coming. It is stored next to the envelope and never inside it.

| State | Meaning |
| --- | --- |
| `draft` | Local payload is still being edited. Not relayable. |
| `queued` | Stored locally and waiting for local submission or mesh relay. |
| `relayed` | Passed to at least one other phone, which signed for it. |
| `uploaded` | A phone with internet handed it to the backend and signed for that. |
| `received` | Received by an authorised peer/backend, but not yet accepted by an authority. |
| `acknowledged` | Durable authority/coordinator acknowledgement exists. |
| `verified` | A trusted operator verified the report or alert content. |
| `expired` | No new relay should occur because `expiresAt` passed. |
| `cancelled` | The sender withdrew it. |
| `rejected` | Authorised processing rejected the message. |
| `failed` | Local processing failed and needs retry or user-visible repair. |

Allowed forward transitions:

```text
draft -> queued
queued -> relayed | uploaded | expired | cancelled | rejected | failed
relayed -> uploaded | received | acknowledged | expired | cancelled | rejected | failed
uploaded -> received | acknowledged | expired | cancelled | rejected
received -> acknowledged | expired | cancelled | rejected
acknowledged -> verified | expired | cancelled
verified -> expired | cancelled
failed -> queued | expired | cancelled
```

Every state after `queued`, except `expired`, `failed`, and `cancelled`, needs a signed receipt that names the message, the state, the time, and the signer. The receipt payload family is defined together with its first use.

`rejected`, `cancelled`, and `expired` are terminal for relay. New evidence should create a new message id rather than rewriting a terminal receipt.

## Payload Families

| `payloadType` | Lowest level | Content |
| --- | --- | --- |
| `incident.sos.created.v1` | 0 | `capturedAt`, `language`, `location`, and `batteryPercent` when known |
| `incident.report.created.v1` | 0 | `capturedAt`, `incidentType`, `urgency`, `location`, `description`, `peopleAffected`, three yes-or-no answers, `visibility`, and `evidence` |
| `public.alert.issued.v1` | 4 | Alert text, category, severity, and region |

Both incident families also carry `incidentId`, `revisionId`, `revisionNumber`, and `reporterScope`. A later edit is a new revision with the next number, never a change of this one.

- `capturedAt` is when the person reported it. `createdAt` in the envelope is when the phone saved it.
- `location.source` says where the place comes from: `gps` with `latitudeE7`, `longitudeE7`, `accuracyMeters`, and its own `capturedAt`; `reporterDescription` with the person's words; or `unknown`. A phone must never fill in a place, accuracy, or battery level that it did not measure.
- `evidence` lists hashes, types, and sizes. It leaves out file names, because they can contain personal data.

## Compact Form

Radio and QR use zlib data (RFC 1950) of the canonical JSON array `[envelope, payload]`, with the preset dictionary that is defined in both implementations. Private messages carry the encrypted payload as base64url text.

- An SOS with its signature must stay below 1024 bytes. The fixture needs 438 bytes, and a test covers the larger encrypted case.
- Nothing may unpack to more than 16 KB. Readers stop at that size before they use more memory.
- The dictionary is part of the protocol. Changing one character needs a new schema version.

## Fixture Set

Fixtures live in `docs/protocol/fixtures/` and are checked by the backend and the app tests:

- `incident-report-envelope.v1.1.json`: guest incident report, with Amharic text, an emoji, quotes, and a line break.
- `sos-envelope.v1.1.json`: guest SOS, also in compact form.
- `public-alert-envelope.v1.1.json`: public alert with `encryption.mode: none`.

Each fixture contains both `payload` and `envelope`. The signatures are real. Their seed is `sha256(testKeyLabel)`, so these keys are public and must never be trusted outside tests. The encryption metadata of the incident and SOS fixtures is an example, because sealing is not implemented yet.