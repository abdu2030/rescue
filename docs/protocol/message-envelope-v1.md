# Versioned Message Envelope Protocol v1

This is the Day 4 baseline contract for RescueMesh messages that may be stored locally, relayed over mesh transport, submitted to the backend, or acknowledged by authorised operators.

The envelope is metadata around an opaque payload. The payload can evolve independently, but every relayable message must carry the same safety-critical envelope fields.

## Goals

- Keep delivery and receipt states truthful.
- Make relay decisions deterministic while devices are offline.
- Bind payload bytes to a stable hash before signing or relaying.
- Support future encryption and signature verification without changing feature UI code.
- Prevent cross-organisation and cross-environment leakage by making audience scope explicit.

## Canonical Envelope Fields

| Field | Required | Description |
| --- | --- | --- |
| `schemaVersion` | Yes | Literal `rescuemesh.message-envelope.v1`. Unknown versions must be rejected unless explicitly migrated. |
| `envelopeId` | Yes | Unique id for this wrapped message instance. Recommended prefix: `env_`. |
| `messageId` | Yes | Stable logical message id across retries and relays. Recommended prefix: `msg_`. |
| `createdAt` | Yes | UTC ISO-8601 creation time. |
| `expiresAt` | Yes | UTC ISO-8601 expiry. Expired messages must not be newly relayed. |
| `logicalClock` | Yes | `{ nodeId, counter, sessionId? }`. Used for deterministic ordering when wall clocks disagree. |
| `priority` | Yes | One of `critical`, `urgent`, `normal`, or `low`. Priority affects queue order, not truthfulness. |
| `audience` | Yes | Scope that may decrypt, process, or display the message. |
| `hopLimit` | Yes | Remaining relay budget. Decrement on each relay. Do not relay when `0`. |
| `payloadType` | Yes | Versioned payload family such as `incident.report.created.v1`. |
| `payloadHash` | Yes | Hash over canonical payload bytes. |
| `signature` | Yes | Signature metadata for the canonical signing input. Verification is future work, but shape is required now. |
| `encryption` | Yes | Encryption metadata. `mode: none` is allowed only for public payloads. |
| `receipt` | Yes | Current local receipt state for this envelope. |

## Identifiers

Identifiers are opaque ASCII tokens and must not embed names, phone numbers, exact location, or organisation secrets.

Recommended prefixes:

- `env_` for envelope ids.
- `msg_` for logical message ids.
- `org_` for organisation ids.
- `inc_` for incident ids.
- `dev_` for device or node ids.
- `key_` for public key references.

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
- `hopLimit` starts from the creator's configured maximum and decrements once per relay.
- A message with `hopLimit <= 0` may be retained locally but must not be relayed again.
- Expiry does not delete audit history. It only stops new relay attempts.

## Payload Hash

Payloads use `json-c14n-v1` canonicalization in v1 fixtures:

- object keys sorted lexicographically,
- arrays keep order,
- no insignificant whitespace,
- strings encoded as UTF-8 JSON,
- numbers are finite JSON numbers.

`payloadHash.value` is base64url-encoded SHA-256 of the canonical payload bytes.

## Signature Metadata

`signature` describes how the envelope will be verified once key management is implemented:

- `algorithm`: `ed25519` for v1 fixtures.
- `keyId`: stable public verification key reference.
- `value`: base64url signature bytes.
- `signedFields`: field names included in canonical signing input.

The current backend tests validate shape and fixture hashes, not cryptographic signatures.

## Encryption Metadata

Supported v1 modes:

- `none`: public payloads only.
- `xchacha20-poly1305`: preferred future local/mesh payload encryption.
- `aes-256-gcm`: allowed for backend-managed integrations.

Encrypted messages must include `keyId`, `nonce`, and at least one recipient descriptor. Never put plaintext secrets in encryption metadata.

## Receipt States

Receipt state is local evidence about this envelope, not a promise that help is coming.

| State | Meaning |
| --- | --- |
| `draft` | Local payload is still being edited. Not relayable. |
| `queued` | Stored locally and waiting for local submission or mesh relay. |
| `relayed` | Passed to at least one peer or backend transport. |
| `received` | Received by an authorised peer/backend, but not yet accepted by an authority. |
| `acknowledged` | Durable authority/coordinator acknowledgement exists. |
| `verified` | A trusted operator verified the report or alert content. |
| `expired` | No new relay should occur because `expiresAt` passed. |
| `rejected` | Authorised processing rejected the message. |
| `failed` | Local processing failed and needs retry or user-visible repair. |

Allowed forward transitions:

```text
draft -> queued
queued -> relayed | expired | failed | rejected
relayed -> received | acknowledged | expired | failed
received -> acknowledged | rejected | expired
acknowledged -> verified | expired
verified -> expired
failed -> queued | expired
```

`rejected` and `expired` are terminal for relay. New evidence should create a new message id rather than rewriting a terminal receipt.

## Fixture Set

Fixtures live in `docs/protocol/fixtures/` and are validated by backend Jest tests:

- `incident-report-envelope.v1.json`: encrypted guest incident report envelope.
- `public-alert-envelope.v1.json`: public alert envelope with `encryption.mode: none`.

Each fixture contains both `payload` and `envelope` so test vectors can recompute the payload hash deterministically.