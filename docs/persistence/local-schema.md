# Local Persistence Schema

Day 5 introduces the local-first persistence foundation for RescueMesh.

## Technology

- Drift owns the Dart schema, migrations, generated row types, and repository implementation.
- SQLite is the test/runtime database engine.
- SQLCipher is bundled by the `sqlite3` v3 build hook, selected with `hooks.user_defines.sqlite3.source: sqlcipher` in `pubspec.yaml`. The empty `sqlcipher_flutter_libs` package is no longer used.
- `RescueMeshDatabase.openEncrypted` applies the raw 256-bit key before schema access. It refuses to open when SQLCipher is missing, because plain SQLite ignores `PRAGMA key` and would store protected data unencrypted.
- The key lifecycle is described in `docs/security/device-security.md`.

## Tables

| Table | Purpose |
| --- | --- |
| `inbound_messages` | Transactional inbox for received envelopes and payloads. |
| `outbound_messages` | Transactional outbox for queued local submissions, receipts, and relay attempts. |
| `incident_revisions` | Append-only immutable incident revisions. |
| `audit_events` | Local audit chain for sensitive operations and delivery evidence. |
| `peer_checkpoints` | Per-peer relay checkpoint and trust window. |
| `sync_cursors` | Per-scope backend or mesh sync cursor. |
| `incident_drafts` | Report being edited (`editing`) and reports the user saved (`saved`). |
| `evidence_attachments` | Evidence linked to one draft. Deleted with the draft. |
| `evidence_variants` | One encrypted file per original, transfer copy, or thumbnail, with its hash, sizes, and file key. |

## Evidence Files

Evidence content is stored outside the database, in `<application support>/rescuemesh/evidence/<attachment>.<variant>.rmev`.

- Each file has its own random 256-bit key. The key exists only in `evidence_variants`, so deleting the row makes the file unreadable.
- Content is split into chunks and encrypted with XChaCha20-Poly1305. Chunk order, the final chunk, and the attachment and variant ids are authenticated, so changed, truncated, reordered, or swapped files are rejected.
- `content_hash` is `sha256:` plus the unpadded base64url digest of the unencrypted content, as in the message envelope.
- The original is stored first. The transfer copy and thumbnail are optional and may be missing.
- When a photo or video is over its limit but its compressed copy is not, only the compressed copy is kept and there is no `original` row.

| Limit | Value |
| --- | --- |
| Photo, video, audio, document | 20 MB, 60 MB, 15 MB, 10 MB |
| Photo or video accepted for compression | 400 MB |
| Files and size per report | 10 files, 150 MB |
| All evidence on the device | 600 MB |
| In-app video and voice note length | 30 seconds, 3 minutes |

The limits are defined once, in `EvidencePolicy`.

## Safety Rules

- Incident revisions are append-only. SQL triggers reject update and delete attempts.
- Inbox and outbox can be written in one transaction when a received envelope needs a receipt queued immediately.
- Outbound delivery state updates are explicit and do not imply authority acknowledgement.
- Audit events are append-only at the repository level and should later be hash-chained with backend verification.
- A saved draft cannot return to `editing` or be overwritten by a late autosave.
- Unfinished drafts and their evidence are deleted 72 hours after the last edit, the next time the app starts. Saved reports are not affected.
- Peer checkpoints and sync cursors are scope-aware so future sync code can avoid cross-organisation leakage.

## Migration Notes

Schema version is currently `2`. Version 2 added the draft and evidence tables and left the version 1 tables unchanged. Future migrations must preserve queued inbox/outbox state, immutable revisions, audit events, peer checkpoints, and sync cursors unless an explicit data migration and retention rule says otherwise.