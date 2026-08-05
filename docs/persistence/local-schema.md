# Local Persistence Schema

Day 5 introduces the local-first persistence foundation for RescueMesh.

## Technology

- Drift owns the Dart schema, migrations, generated row types, and repository implementation.
- SQLite is the test/runtime database engine.
- SQLCipher keying hooks are applied by `RescueMeshDatabase.openEncrypted` with `PRAGMA key` before schema access.
- The resolved `sqlcipher_flutter_libs` package is obsolete with `sqlite3` v3 and intentionally does not provide native libraries. Production encrypted builds must configure the `sqlite3` v3 SQLCipher build hook or a platform SQLCipher library before release.

## Tables

| Table | Purpose |
| --- | --- |
| `inbound_messages` | Transactional inbox for received envelopes and payloads. |
| `outbound_messages` | Transactional outbox for queued local submissions, receipts, and relay attempts. |
| `incident_revisions` | Append-only immutable incident revisions. |
| `audit_events` | Local audit chain for sensitive operations and delivery evidence. |
| `peer_checkpoints` | Per-peer relay checkpoint and trust window. |
| `sync_cursors` | Per-scope backend or mesh sync cursor. |

## Safety Rules

- Incident revisions are append-only. SQL triggers reject update and delete attempts.
- Inbox and outbox can be written in one transaction when a received envelope needs a receipt queued immediately.
- Outbound delivery state updates are explicit and do not imply authority acknowledgement.
- Audit events are append-only at the repository level and should later be hash-chained with backend verification.
- Peer checkpoints and sync cursors are scope-aware so future sync code can avoid cross-organisation leakage.

## Migration Notes

Schema version is currently `1`. Future migrations must preserve queued inbox/outbox state, immutable revisions, audit events, peer checkpoints, and sync cursors unless an explicit data migration and retention rule says otherwise.