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
- Let phones carry a report that they cannot read.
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

The counter puts the messages of one writer in order, also when its clock was wrong. A phone does not refuse a message because its counter was used before or is lower than expected: messages arrive in any order, a restored phone may count again, and an honest SOS must not be lost for that.

## Duplicates

The same rules hold for every phone and for the server.

- **One message** is one signing key together with one `messageId`. However often it arrives, it is stored once, and every sender gets the same receipt.
- **The same content:** two copies may differ only in `hopsMade`, which nobody signed. The copy with the lowest number is kept.
- **Other content** with the same key and `messageId` is refused. The first one stays. `payloadHash` and the signature cover the content, so nobody except the writer can cause this. There is one honest case: a phone that lost its locked copy, because its storage was damaged, locks the same report once more. Phones and the server keep the first copy, and what is inside is the same.
- **One incident** has one beginning: one `incident.sos.created.v1` or `incident.report.created.v1` for each signing key and `incidentId`. A second one is refused. Everything later is a correction or a cancellation with a message number of its own.
- **An incident belongs to the key that began it.** The incident id is random and stays the same on every phone, but every phone that carries a report can read it. So somebody can write a message of their own with the same id. Phones carry both, and the centre must keep them apart by the signing key and never merge them by the id alone.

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

Each kind of message has one audience. A phone neither stores nor passes on a message with another one, whatever its writer signed:

| Payload type | Audience |
| --- | --- |
| `incident.sos.created.v1`, `incident.report.created.v1`, `incident.corrected.v1`, `incident.cancelled.v1`, `incident.attachment.added.v1` | `incident` |
| `message.receipt.v1` | `device`. It proves nothing when it names another one than the writer of the message. Who may carry it is in [How a Receipt Comes Back](#how-a-receipt-comes-back) |
| The seven types of `public-records-v1.md`, such as `public.alert.issued.v1` | `public` |
| `member.availability.changed.v1`, `assignment.changed.v1`, `incident.changed.v1` | `organisation`, and nothing else in it than the organisation and `regionId` for a member with areas |

- **Organisation and team:** only the server can check who is a member. So a message for an organisation goes straight to the server, see `synchronisation-v1.md`, and phones refuse such messages from each other. There is no type for a team yet.
- **Place:** only what the server tells everybody names a region, and a command of a member with areas, see `public-records-v1.md` and `synchronisation-v1.md`. The place of a phone never decides whether it carries or hands over a message, and no phone tells another one where it is. When a region decides what is shown first, a place that is unknown, old, or not exact enough counts as inside. So a wrong place can show one alert too many, but never hide one. The app does not know its place yet, so it shows the alerts of all regions.

## Expiry and Hop Limit

- `expiresAt` prevents stale reports and old public alerts from circulating indefinitely.
- `hopLimit` is set once by the creator. Reports and SOS use `7`.
- **A writer can sign a higher limit, but no phone follows it.** While the writer is a guest, a message travels over 7 phones at most (`SenderQuota.hops`). Every writer counts as a guest until devices are registered. Alerts of an organisation may go further then, up to their own limit.
- Every relay hands on a copy with `hopsMade` raised by one. A message with `hopsMade >= hopLimit` may be retained locally but must not be relayed again.
- `hopsMade` can be lowered by a dishonest relay, because it is not signed. Expiry, the rules for [duplicates](#duplicates), and quotas per phone limit what that achieves. It can never raise the limit.
- Reports and SOS expire after 72 hours.
- Expiry does not delete audit history. It only stops new relay attempts.

### Wrong Clocks

A phone whose battery was empty can start with a date that lies years back. Somebody can also set the year of another calendar: in the Ethiopian one it is seven or eight years less. Without a network nobody corrects that, and an SOS written then is a real one.

- **No message is older than the app.** So a `createdAt` before `2026-01-01T00:00:00Z` says only that nobody knows the time (`earliestTime` in app and server). No date ends such a message. It is never `tooOld`.
- Every phone that carries it deletes it three days after it came, as every other message. It travels over 7 phones at most. So it is gone 21 days after its writer handed it over for the last time, at the latest.
- The phone that wrote it passes it on for three days from the moment when its clock is right again. Until then it does not end.
- `expiresAt` is still at most 72 hours after `createdAt`. Otherwise it is refused.
- The app says "Time not known" instead of a date, and puts such a report on top of the list.
- The same is true for a message from the future: no date ends it in time, and the same two limits do.
- A clock that is wrong by less is not noticed. When it is more than 72 hours behind and after the beginning of 2026, others refuse the message as `tooOld`. A phone whose clock is more than 72 hours ahead refuses what others write, and deletes what it carries for them.
- Nobody gains anything with a date before 2026 that they could not have with one in the future.

## Trust Levels

| Level | Who | May create | Shown as |
| --- | --- | --- | --- |
| 0 | Guest. The key was made on the phone and never registered. | SOS and reports. Starting limits: 3 open SOS and 5 reports in 24 hours. | Unverified sender |
| 1 | Registered citizen | Also witnesses and family messages | Registered sender |
| 2 | Verified volunteer | Also availability and accepted runs | Volunteer, with organisation |
| 3 | Responder or coordinator | Also task updates, hazards, and assignments | Role and organisation |
| 4 | Organisation or server key | Also alerts, revocations, drop points, and receipts that say `received` | Official or organisation |

The level is only a claim. A receiver that cannot prove a higher level treats the sender as level 0. The app signs reports and SOS with level 0, also when somebody is signed in, because other phones cannot check a registration yet. A command for an organisation has a higher level, and the server compares it with the role of the person at that moment.

The limits apply where messages are accepted from other phones. They never stop a person from saving a report on their own phone.

## Payload Hash

Payloads and signing inputs use `json-c14n-v1` canonicalization:

- object keys sorted lexicographically,
- arrays keep order,
- no insignificant whitespace,
- strings encoded as UTF-8 JSON,
- numbers are whole numbers up to 2^53 - 1. Programming languages write fractions differently, so a position is stored as `latitudeE7`.

`payloadHash.value` is base64url-encoded SHA-256 of the canonical payload bytes. For a locked message, that is the hash of the locked text, so a phone can check the message without opening it.

## Signature

- `algorithm`: `ed25519`.
- `keyId`: `key_<device id>_ed25519_<16 characters>`.
- `publicKey`: unpadded base64url public key.
- `value`: unpadded base64url signature over the canonical envelope without `signature` and `hopsMade`.

The ids come from `f`, the lowercase hex SHA-256 of the public key bytes: the device id is `dev_` plus characters 0 to 23, and the key id ends with characters 24 to 39. A receiver calculates both and rejects the message when `keyId` or `logicalClock.nodeId` differ. It also rejects the seven weak public keys of Ed25519, because a signature that anybody can write fits them.

A valid signature means that the message is unchanged and comes from that device. It does not say who the person is or that the report is true.

## Encryption Metadata

| `mode` | Used for | Other fields |
| --- | --- | --- |
| `none` | Messages for the `public` audience, and only for them | None |
| `hpke-x25519-sha256-chacha20-poly1305` | SOS, reports, corrections, cancellations, and descriptions of files that travel | `keyId`, `recipients` |
| `unsealed` | `message.receipt.v1`, and messages from a member for the server of an organisation. Any other message only inside the phone that wrote it | None |

Any other mode or field makes the message invalid. A readable private message is refused by phones and by the backend.

### Locked Messages

Only the coordination centre can open an SOS or a report. Phones that carry it cannot (decided on 2026-12-30).

- The design is HPKE (RFC 9180), base mode, with X25519, HKDF-SHA256, and ChaCha20-Poly1305. RescueMesh has no cryptography of its own here. Both implementations are tested with the example in A.2 of the RFC.
- `keyId` is `key_<organisation id>_x25519_` and the first 16 hex characters of the SHA-256 of the public key of the centre. `recipients` is `[{ "type": "organisation", "id": "<organisation id>" }]`.
- `info` is the text `rescuemesh-seal-v1`. The additional data is the canonical JSON of the signed fields without `payloadHash`. So a locked text opens only inside the envelope that it was made for.
- The canonical payload is filled up with spaces to a multiple of 128 bytes, so its length says less about what it holds.
- The payload travels as unpadded base64url of the one-time public key, the locked text, and its 16 check bytes.
- Every message has a one-time key of its own. The phone that wrote a message cannot open the locked copy either. It keeps its readable one.
- The locked text does not prove who wrote it. The signature does.

A report is stored readable and signed first, with `mode: unsealed`, because that must work without any key. When another phone asks for it for the first time, the phone locks the payload and signs a new envelope: a new `envelopeId`, the same `messageId`, the same number in `logicalClock`, and the same times. It keeps that copy, so every phone gets the same one.

**What stays readable** for each phone that carries it: when the message was written and expires, how urgent it is, which device wrote it, the number of the incident, and whether it is an SOS, a report, a correction, or a cancellation. Of a photo or recording it sees how large the locked file is. It does not see a place, the kind of emergency, or anything that the person said.

Where the key of the centre comes from is in `docs/security/device-security.md`. A version without a key locks nothing, and no report leaves the phone.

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
| `failed` | The last attempt to pass it on did not work. The other phone may still have it. |

Allowed forward transitions:

```text
draft -> queued
queued -> relayed | uploaded | received | acknowledged | verified | expired | cancelled | rejected | failed
relayed -> uploaded | received | acknowledged | verified | expired | cancelled | rejected | failed
uploaded -> received | acknowledged | verified | expired | cancelled | rejected
received -> acknowledged | verified | expired | cancelled | rejected
acknowledged -> verified | expired | cancelled | rejected
verified -> expired | cancelled
failed -> queued | relayed | uploaded | received | acknowledged | verified | expired | cancelled | rejected
```

A state may skip others, because receipts can be lost on the way and each one proves its own state. No state goes back to a weaker one.

`relayed`, `uploaded`, `received`, `acknowledged`, `verified`, and `rejected` need a signed receipt. `expired` follows from the clock, so it is calculated and not stored. A message that was `received` or more before it expired keeps that state on the screen.

`rejected`, `cancelled`, and `expired` are terminal for relay. New evidence should create a new message id rather than rewriting a terminal receipt.

## Receipts

A receipt is a message of its own, `message.receipt.v1`. Its payload names the message (`messageId`) and the `state`, and for `rejected` a `reason`: `duplicate`, `notEnoughInformation`, `outsideArea`, or `other`. The envelope adds who says it and when. It is signed by the phone or server that it speaks about, and addressed to the device that sent the message.

| State | Who may sign it | Lowest proven level |
| --- | --- | --- |
| `relayed` | The phone that now carries the message | 0 |
| `uploaded` | The phone that handed it to the backend | 0 |
| `received` | The coordination centre | 4 |
| `acknowledged`, `verified`, `rejected` | A coordinator | 3 |

A phone accepts a receipt only when all of this is true:

1. envelope and payload have exactly the defined fields,
2. the receipt is about a message that this phone wrote,
3. payload hash and signature are valid,
4. `exercise` is the same as in the message, so practice never confirms a real report,
5. the signer has the level in the table, claimed and proven,
6. a `relayed` receipt is not signed by the sender of the message.

Any other receipt changes nothing. When it is about a message of this phone and fails rule 3 to 6, the audit log records the refusal.

- No phone can prove a level above 0 to another one yet, see `accounts-and-devices-v1.md`. There is one exception: the test server, whose device id is built into development, staging, and exercise builds (`AppEnvironmentConfig.centreServerId`). From everybody else, the app refuses every `received`, `acknowledged`, `verified`, and `rejected` receipt. A production build knows no server and refuses all of them.
- A phone signs its `relayed` receipt after the message is in its storage, never before, and its `uploaded` receipt after the server answered that it has the message. For its own messages it always does. For a message of somebody else it signs `uploaded` only when it could not keep the answer of the centre, which says more. See `gateway-batch-v1.md`.
- `relayed` and `uploaded` are statements of phones that nobody checked. One person can sign with many keys, so a high number of phones proves nothing. The app keeps at most 50 of each per message, and 20 refusals per report.
- Expiry stops a receipt from being passed on. One that arrives late still proves its state.
- The time in a receipt comes from the signer's clock. The app shows it only within the time between saving the message and receiving the receipt.

### How a Receipt Comes Back

A receipt can be read by everybody who carries it. So who may carry it depends on what it tells about people.

| Receipt | Way | Why |
| --- | --- | --- |
| `relayed`, `uploaded` | From the phone that signed it to one phone that carries the same message, and from there only to the writer | It names two phones that were near each other, or near the same third one. Nobody else needs to know that |
| `received`, `acknowledged`, `verified`, `rejected` | Over any phone, 7 at most, also over those that never had the message | It names the writer and the centre, and no phone in between. For the writer it matters most |

- **The `relayed` receipt for a report** goes with the answer to the phone that brought it. That for a photo or recording comes later, when the whole file is there, so it is offered to every phone nearby. So is `uploaded`.
- **A phone carries the word of the centre only when the signer has proved the level in the table above.** Otherwise anybody could fill phones with invented answers. Now that is only the test server. All others are refused as `notAllowed`.
- **One answer of the centre for each message.** A later one, such as `acknowledged` after `received`, takes the place of the earlier one. It also deletes the `relayed` and `uploaded` receipts of other phones about this message, because they tell the writer nothing new. An answer that says less than the one that is here is not taken.
- **Three phones that say the same** about one message are enough. A receipt about a message that the phone does not carry is not taken.
- **When the writer has the word of a phone,** the carrier deletes its copy at once. All others are deleted after 72 hours. So no phone collects a history of who was near whom.

## Corrections and Cancellations

A report is never changed after it was signed. The person who wrote it adds a message instead:

- `incident.corrected.v1` carries `changes`, with only the fields that are different. An unmentioned field stays as it was. The answers to the questions after an SOS are such messages too. They may leave the phone only when the SOS itself may.
- `incident.cancelled.v1` carries a `reason`: `mistake`, `noLongerNeeded`, or `duplicate`. For an SOS, `noLongerNeeded` means that the person said "I am safe now". Phones that have the report show it as cancelled and keep the history. Nothing can follow a cancellation.

**A cancelled report travels no further.** A phone that has the cancellation does not offer or give the report and its corrections any more, whichever of them came first. It goes on passing the cancellation, so that every phone with the report learns about it. The messages stay on the phone until they expire, and a report never stays longer than its cancellation. Only a cancellation with the same signing key and the same `incidentId` counts.

Both carry `parentRevisionId` and the next `revisionNumber`, and take `priority` and `exercise` from the report. A receiver applies them in the order of `revisionNumber`, and only when they are signed by the device that signed revision 1. A phone that carries them cannot read either, so this is a rule for the coordination centre.

## Photos, Videos, and Recordings

A file does not fit into a message. So `incident.attachment.added.v1` describes one file, and the file itself follows in pieces, see `peer-session-v1.md`. The payload is the only one with two halves:

| Field | Who can read it | Content |
| --- | --- | --- |
| `file` | Everybody | `bytes`, the size of the locked file. `hash`, its SHA-256. `pieceBytes`, always 262144. `pieces`, the SHA-256 hashes of all pieces, one after the other. Both are base64url without `=` |
| `sealed` | The coordination centre | `incidentId`, `attachmentId`, `variant`, `format` (`rmev-v1`), and `key`, locked like every other private message |

- **The file is locked already.** It lies on the phone encrypted with a random key of its own, and travels exactly like that. The format is in `docs/persistence/local-schema.md`. Its context is `<attachmentId>/<variant>`.
- **A phone that carries it can check it, and cannot open it.** The signature covers both halves. So each piece is proven before it is kept, whoever gives it, and the pieces can come from several phones.
- `payloadHash` covers the whole payload with both halves. A payload with any other field is refused.
- A file has at most 64 MB. That is 256 pieces, whose hashes need 11 KB, so the description stays below 16 KB. The largest video of a report has 60 MB.
- **What travels:** the smaller copy without the data of the camera, when there is one. Otherwise the original, for example for a voice note. Thumbnails stay on the phone.
- **When:** the phone writes the description once another phone has signed for the report. Until then the person can delete the report without a trace.
- **Priority:** `normal` for a critical or urgent report, `low` for others. So a file never goes before the text of any urgent report. It expires together with its report.
- **The receipt** of the description says `relayed` only when the phone has the whole file and has compared its hash. A phone that has only the description gives no receipt. So "1 phone nearby is carrying it" is true for each photo.
- A cancellation of the report stops its files too.
- The centre finds the file by `attachmentId` in `evidence` of the report. After it opened a file, it must compare the content with `contentHash` there.

## Payload Families

| `payloadType` | Lowest level | Content |
| --- | --- | --- |
| `incident.sos.created.v1` | 0 | `capturedAt`, `language`, `location`, and `batteryPercent` when known |
| `incident.report.created.v1` | 0 | `capturedAt`, `location`, `visibility`, `evidence`, and what the person said: `incidentType`, `urgency`, `description`, `peopleAffected`, and three yes-or-no answers |
| `incident.corrected.v1` | 0 | `changes` and `parentRevisionId` |
| `incident.cancelled.v1` | 0 | `reason` and `parentRevisionId` |
| `incident.attachment.added.v1` | 0 | `file` and `sealed`, see [Photos, Videos, and Recordings](#photos-videos-and-recordings) |
| `message.receipt.v1` | 0, see [Receipts](#receipts) | `messageId`, `state`, and `reason` for a refusal |
| `public.alert.issued.v1`, `device.revoked.v1`, `emergency.numbers.published.v1`, `service.settings.published.v1`, `courier.drop-point.published.v1`, `download.published.v1`, `place.published.v1`, `server.keys.published.v1` | 4 | What the server tells everybody, see `public-records-v1.md`. They get no `message.receipt.v1` |
| `assignment.changed.v1` | 3 | What a coordinator asks a member to do, see `synchronisation-v1.md`. As for `member.availability.changed.v1`, only the signed answer of the server says `accepted` |
| `incident.changed.v1` | 2 | What a member says about an emergency that several people work on, see `incident-changes-v1.md`. It is readable for the server, and gets no `message.receipt.v1`. It is not `incident.corrected.v1`, which only the writer of a report can send |
| `member.availability.changed.v1` | 2 | `accountId` and `availableMinutes`, see `synchronisation-v1.md`. It never goes to another phone directly, and gets no `message.receipt.v1`: the signed answer of the server says `accepted` |

`changes` can hold every field of a report, and these two:

| Field | Values | Meaning |
| --- | --- | --- |
| `mobility` | `canMove`, `canMoveHurt`, `cannotMoveHurt`, `trapped` | The answer to "Can you move?". Only an SOS has it |
| `peopleAffectedIsMinimum` | `true`, `false` | `true` when there can be more people than `peopleAffected` says. Left out means `false`. A report can carry it from the start |

`incidentType` is one of `medical`, `fire`, `flood`, `buildingCollapse`, `violence`, `missingOrTrapped`, `road`, `powerOrGas`, or `other`.

- A skipped question is left out, in an SOS and in a report. A receiver must show it as unknown and not as "no". The app never fills in a likely answer, because the person would sign it.
- `urgency` decides the `priority` of a report. A report without it is `urgent`: it must not wait because nobody said how urgent it is. An answer that is added later does not change the priority.
- The app derives nothing from an answer. "I am trapped" does not set `hasInjuredOrTrapped`, so a coordinator can see what the person said.
- A value that the receiver does not know changes nothing it shows. The message itself is kept.

The other incident families also carry `incidentId`, `revisionId`, `revisionNumber`, and `reporterScope`.

- `capturedAt` is when the person reported it. `createdAt` in the envelope is when the phone saved it.
- `location` is a position with its accuracy, its own time, and its source, the words of the person as `description`, or both. Without a position, `source` is `reporterDescription`, `withheld`, or `unknown`. See `positions-v1.md`. A phone must never fill in a place, accuracy, or battery level that it did not measure.
- `evidence` lists hashes, types, and sizes. It leaves out file names, because they can contain personal data.

## Compact Form

Radio and QR use zlib data (RFC 1950) of the canonical JSON array `[envelope, payload]`, with the preset dictionary that is defined in both implementations. Locked messages carry the payload as base64url text.

- An SOS with its signature must stay below 1024 bytes. The locked fixture needs 841 bytes.
- Nothing may unpack to more than 16 KB. Readers stop at that size before they use more memory.
- The dictionary is part of the protocol. Changing one character needs a new schema version.

## Fixture Set

Fixtures live in `docs/protocol/fixtures/` and are checked by the backend and the app tests:

- `incident-report-envelope.v1.1.json`: guest incident report, with Amharic text, an emoji, quotes, and a line break.
- `incident-correction-envelope.v1.1.json`: correction of that report by the same phone.
- `incident-cancellation-envelope.v1.1.json`: cancellation that follows the correction.
- `incident-attachment-envelope.v1.1.json`: description of the photo of that report. `file` says how to make the bytes that it describes.
- `sos-envelope.v1.1.json`: guest SOS, also in compact form.
- `sos-answer-envelope.v1.1.json`: answers that were added to that SOS by the same phone.
- `delivery-receipt-envelope.v1.1.json`: receipt of the coordination centre for that SOS.
- `public-alert-envelope.v1.1.json`: public alert with `encryption.mode: none`.
- `gateway-batch.v1.json`: what a phone hands over to the server, and the answer. See `gateway-batch-v1.md`.
- `public-records.v1.json`: what the server tells everybody. See `public-records-v1.md`.
- `synchronisation.v1.json`: what a member tells an organisation, and the answers of the server. See `synchronisation-v1.md`.

Each of the envelope files contains both `payload` and `envelope`. Locked ones also have `sealed`, which travels in place of the payload.

The signatures and locks are real. The seed of a signing key is `sha256(testKeyLabel)`, the secret key of the centre is `sha256(centreKeyLabel)`, and the one-time key of each file is `sha256("rescuemesh test ephemeral " + messageId)`. So all these keys are public and must never be trusted outside tests. No build of the app uses them.