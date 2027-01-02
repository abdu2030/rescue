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
| `inbound_messages` | Locked messages that this phone carries for others, and receipts for other phones. One row for each signing key and message number. |
| `inbound_ways` | When such a message arrived, and over how many phones, for the first three times. It does not say which phone brought it. Deleted with the message. |
| `carried_files` | How many pieces of a photo or recording of somebody else are here and checked, and the name of its file. Deleted with the message that describes it. |
| `described_files` | Which message describes a photo or recording of this phone, and which copy travels. Deleted with the evidence. |
| `outbound_messages` | Transactional outbox for queued local submissions and relay attempts, with the delivery state and the locked copy that travels. Linked to its incident. |
| `message_receipts` | Checked receipts for messages of this phone, one per message, signer, and state. They cannot be changed or deleted. |
| `incident_revisions` | Append-only immutable incident revisions. |
| `audit_events` | Local audit chain for sensitive operations and delivery evidence. |
| `peer_checkpoints` | Per-peer relay checkpoint and trust window. Not used by phones nearby: they compare their messages without remembering whom they met. |
| `public_records` | What the server tells everybody, one row for each subject, as the server signed it: alerts, blocked phones, emergency numbers, settings, drop points, downloads, places for the map, and other server keys. Checked before it is stored. See `docs/protocol/public-records-v1.md`. |
| `saved_maps` | The maps of areas on this phone: one row for each area and state, with the record that the server signed, the name of its file, and how much of it is safe on the disk. `loading`, `active`, and `earlier` have a file, and `damaged`, `returned`, and `withdrawn` are only notes. The table itself refuses an active or earlier map that is not complete. See `docs/protocol/map-packages-v1.md`. |
| `sync_cursors` | Up to where this phone knows what is new, one row for each organisation and one for `public_records`. The server makes the text, and the phone only sends it back, see `docs/protocol/synchronisation-v1.md`. It is written in the same transaction as the changes that came with it, and the one of an organisation belongs to the person who fetched them. |
| `sync_subjects` | What is new in an organisation, one row for each subject, as the server sent it. Each change about an emergency has a subject of its own, so none replaces another one. What is known about the emergency is calculated from them and stored nowhere. Deleted when the person signs out, when somebody else signs in, and when the organisation does not want this phone any more. |
| `sync_commands` | What a member told an organisation, with its signed message and what became of it. For a change about an emergency, `subject` is the number of its message. `received` needs the time that the server signed. Deleted 7 days after it expired on the clock of the server, and when the phone was blocked. |
| `logical_clocks` | Last message number per device key. A number is never used twice. |
| `incident_drafts` | Report being edited (`editing`) and reports the user saved (`saved`), linked to the incident made from them. |
| `evidence_attachments` | Evidence linked to one draft. Deleted with the draft. |
| `evidence_variants` | One encrypted file per original, transfer copy, or thumbnail, with its hash, sizes, and file key. |
| `unsigned_incidents` | An SOS that is stored but not signed yet. Empty most of the time. |
| `trusted_devices` | Devices nearby that the person compared or blocked, with the public key and when each was last connected. Strangers are not in it. |
| `refused_sessions` | How often a phone nearby was turned away, one row for each of five reasons. It does not say which phone. |
| `refused_messages` | How often a message of another phone was not stored, one row for each of five reasons. It does not say which message or phone. |
| `battery_samples` | Battery level and charging state while the app is open, every ten minutes, for seven days. |

## Saving a Report or SOS

`IncidentOutbox` stores these in one transaction, so either all of them exist or none:

1. the first revision, with the payload and its signed envelope in `revision_json`,
2. the message in the outbox, in state `queued`,
3. an audit event that names ids and hashes, never what the report says,
4. for a report, the link from its draft, which also stops it from being queued twice.

The app says that something is saved only after this transaction.

An SOS is safe before that. Signing takes up to seconds on a slow phone, so `storeUnsigned` first writes what is needed to `unsigned_incidents`, in one small step. The transaction above removes that row again. If the app is closed in between, the next start signs and queues the SOS with its original time. If signing fails while the app is open, the row is deleted and the app says that nothing was saved.

- An SOS may not leave the phone for 10 seconds after it was signed. The end of that time is stored in `next_attempt_at`, so it also ends when the app is closed. An answer or correction that is added in this time waits for the same moment. Cancelling in this time removes the SOS and its answers, and no other phone ever had them.
- The sixth report in 24 hours waits until the first of the five before it is 24 hours old (`SenderQuota`). This time is stored in `next_attempt_at` too. An SOS never waits for it.
- The answers after an SOS are saved one after the other, each as its own signed revision. The next question does not wait for that. When an answer cannot be stored, the page says so and keeps it for another try, but only while the page is open.
- The outbox hands out messages by priority, then expiry, message number, and envelope id.
- Messages are stored with `encryption_mode` `unsealed`. What travels is a locked copy in `sealed_envelope_json` and `sealed_payload_json`, made when the first phone asks for the message. A version without the key of a coordination centre makes none: no report leaves the phone, and phones nearby do not learn that it exists. See `docs/protocol/message-envelope-v1.md`.
- Queueing the same envelope again changes nothing.
- `OutgoingMessages.give` is the only way for a message out of the phone. In one transaction it stores the locked copy and notes the attempt, and only then gives the message to the radio. Cancelling relies on it. When the attempt did not work, `failed` stores the reason, but it never replaces a state that a receipt has proved.

## Delivery States

`DeliveryReceipts.accept` is the only way to a state that somebody else has to prove. It checks the receipt as described in `docs/protocol/message-envelope-v1.md`, then stores it together with the new state and an audit event `receipt.accepted`. A refused receipt changes no state and leaves the audit event `receipt.refused`.

- A trigger rejects every such state in `outbound_messages` that has no stored receipt, whatever code writes it.
- A receipt that arrives late is stored, but never moves the state back.
- `expired` is calculated from `expires_at` when the state is shown.
- `state_reason` holds why the last attempt of an own message failed, as the name of a `PassOnFailure`. `noAnswerOfServer` and `refusedByServer` are about the server, all others about a phone nearby.
- The way of a report and its list of changes are built from messages and receipts, read in one transaction. There is no separate copy of it that could be wrong.

## Messages of Other Phones

`MessageInbox` is the only way for them into this phone. It checks each one as described in `docs/protocol/peer-session-v1.md` and stores it together with the receipt of this phone, in one transaction. The receipt is given out only after that.

- This phone cannot read them. They stay as they arrived, and only `hopsMade` goes up when they are passed on.
- The key of a row is the signing key together with the message number. So nobody can take the place of a message by using its number.
- A message that arrives again is stored only once, and gets the same receipt as the first time. `storeAgain` adds a row to `inbound_ways`, up to three, and keeps the copy with the fewest hops. Everything else in the two copies must be equal. Its signature is not checked again, because it is the one that was checked the first time.
- Receipts of other phones have no ways, because nobody needs to know how a receipt came back.
- Which receipts this phone carries for others is in `docs/protocol/message-envelope-v1.md`, "How a Receipt Comes Back". Checking what is here, storing the new one, and deleting what it replaces happen in one transaction. A receipt of a phone is deleted as soon as the writer has it.
- `MessageInbox.takeAnswerOfCentre` keeps the answer that the server gave for an uploaded message, after the same checks as for one that came over the radio. A message of somebody else has been uploaded when an answer of the centre about it is here. So it needs no mark of its own, and an answer that came over another phone saves the upload.
- `MessageInbox.confirmUpload` signs `uploaded` with the key of this phone, once for each message: for its own messages, and for one of somebody else when the answer of the centre found no room here. For a message of its own it proves the state at once. When an answer of the centre comes, a queued one is deleted.
- Other content under the same number, and a second beginning of the same incident by the same writer, change nothing and are refused.
- `from_peer_id` stays empty. Otherwise the table would show who met whom.
- They are deleted when they expire, and 72 hours after they arrived at the latest, at every start and before each connection. The receipts that this phone gave for them go too.
- At most 10,000 are stored. None is larger than 16 KB, so they need less than 200 MB (NFR-015).
- `storeInbound` keeps the limits in the same transaction. First the writer of the new message loses what is too much: only its newest 3 open SOS, its newest 15 reports, and 100 messages in all stay. Then, when more than 10,000 are stored, the least important ones go: cancelled reports, then the lowest priority, then receipts before reports, then what ends sooner. If the new message is among them, everything is undone and it is refused as `full`.
- A report whose cancellation is here stays but does not leave the phone any more (`mustStay`). This is not stored in the row. It is read each time from the messages, so the order in which they came does not matter. A cancelled report is deleted together with its cancellation at the latest, because without it the report would travel again.
- To find the least important ones, the phone looks at all rows. That took about half a second on a computer with 10,000 rows, so 100 more go at the same time and the next 100 messages need no search.
- `bytes` and `hops_made` repeat what is in the envelope. So the list for another phone needs only an index and never opens the messages: 3,000 took 130 ms instead of 320 ms on a computer.
- "What this phone keeps" and "Is this phone ready?" say that the phone carries them, and how many. Cancelled ones do not count. The diagnostic report also says how many were cancelled and how many messages came more than once.

## Files of Other Phones

`CarriedFiles` keeps them in `<application support>/rescuemesh/carried`, one file for each description, with a random name. This phone cannot open them. How they come is in `docs/protocol/peer-session-v1.md`.

- A piece is checked first, then written and flushed to the disk, and only then counted in `checked_pieces`. So a piece that counts is there, also when the app or the phone stops in between. What was written and not counted is overwritten.
- At the first use after a start, the phone compares the length of each file with the number. If the disk lost something, the number goes back.
- After the last piece, the whole file is read once more. The state becomes `complete` in the same transaction that queues the receipt. A file that can never be right becomes `refused`, and its content is deleted.
- **The room:** 200 MB together with the messages of others, which come first (NFR-015), and 64 MB for the files of one writer. The place goes to the more important reports, and then to files that have begun. Everything without a place is deleted.
- Cancelled and expired: the file is deleted the next time the phone looks at its files. That is at every start, and while another phone is connected with every change of the messages. Files without a row are deleted then too.
- They are not taken over from damaged storage, because other phones have them.

## Files of Maps

`StoredMaps` keeps them in `<application support>/rescuemesh/maps`, one file for each map, with a random name that never changes. They are not encrypted, because everybody can load them from the server.

- `append` writes what arrives, flushes it to the disk, and only then counts it in `loaded_bytes`. What was written and not counted is cut off before the next part.
- `activate` is the only way to the state `active`. It compares the whole file with the record first, and then changes all rows of the area in one transaction.
- At the first use after a start, the phone compares the length of each file with its row, and looks at the first bytes of the maps that are complete. A broken one is replaced by the earlier map, or loaded again.
- Files without a row are deleted then, and after every change.

## Files of This Phone

`OutgoingFiles` writes the description of a file once another phone has signed for its report. It reads the encrypted file once, for the hashes. The stored file itself travels, so nothing is copied.

- The copy that travels is `transfer` when it exists, and `original` otherwise. `thumbnail` never leaves.
- A file is given only while its report is neither cancelled, refused, nor expired.
- "Is every report passed on?" counts reports, not files. The page of a report shows each file with the state of its own description.

## Correcting and Cancelling

A correction is a new signed revision and a new message. The earlier ones stay as they are.

Until the first attempt to pass a report on, its sender can remove it completely: its messages, revisions, draft, and evidence are deleted, and the audit log keeps only that it was withdrawn. After an attempt, even a failed one, another phone may have it. Then the history stays, a signed cancellation is queued, and messages of that report that still wait are marked `cancelled` and not passed on.

A cancelled or refused report accepts no further changes.

## One Shared Storage

`openDeviceStorage` opens the database, the device key, and the evidence folder. `SharedDeviceStorage` gives all features the same instance, because two open connections would not notice each other's changes. A failed start is tried again at the next use.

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
| Free space that evidence must leave on the phone | 200 MB |

The limits are defined once, in `EvidencePolicy`. The app warns when less than 500 MB is free.

## Room for an SOS

Other apps can fill the phone too. So `EmergencyReserve` holds 4 MB in `<application support>/rescuemesh/reserve.bin`, filled with random content.

- When the storage cannot be opened, or a report, correction, cancellation, or SOS cannot be written because the phone is full, the file is deleted and the write is tried once more. Nothing is stored twice, because the failed transaction left nothing behind.
- Photos, videos, and automatic saving of drafts never get this space.
- The file is written again at the next start, if there is room.
- A phone that is already full when the app starts for the first time has no reserve. "Is this phone ready?" then says that space is low and does not claim that some is kept.

## Damaged Storage

A power cut, a failing flash chip, or a lost key must never stop somebody from saving an SOS.

Every write waits until it is on the disk (`synchronous` is `FULL`), so closing the app or cutting the power at any moment leaves each report complete or not there at all.

At every start the app reads the whole database once (`PRAGMA quick_check`). When Android starts the app without a screen, it reads only what it needs, repairs nothing, and cleans up nothing. If the file is damaged, it ends, and the next start of the app does all that. When the file is damaged, or its key is gone:

1. The whole folder `rescuemesh` is renamed to `rescuemesh-unreadable-<time>` in one step, and new storage is started.
2. Every row that is still readable is copied, from both ends of each table, so that only the damaged part is missing. SQLCipher authenticates each page, so a changed row is never taken over. Evidence files move with their rows.
3. A report is stored twice, as a message and as a revision. If one copy is lost, the other replaces it. A message that is rebuilt this way counts as already tried once, so it can be cancelled but not removed without a trace.
4. A delivery state whose receipt is lost goes back to `queued`. Claiming less is safe, because phones recognise a message that they already have.
5. Message numbers continue from the number of seconds since 1970, because the last used number may be lost. So numbers may skip, but are never used twice.

Saved maps and their files are taken over too, because the phone may have no internet to load them again.

What an organisation shared is not copied, and neither is the cursor: the server sends it again. With only a part of it, something could be missing without anybody noticing. What the person told the organisation is copied.

Steps 2 to 5 are one transaction. If the app is closed before it ends, the next start does it again, and reports that were removed later do not come back.

One damaged page loses no report, except the first page and the pages that say where the tables are. Then nothing can be found, and new reports can still be saved.

"My reports" says that older reports may be missing for as long as the old folder exists, which is 30 days. For the first 72 hours, the lifetime of a report, the status line and "Is this phone ready?" do not claim that no report is waiting.

Not covered: damage that happens while the app is open is repaired at its next start.

## Clean-Up

At every start the app deletes, in this order:

1. unfinished drafts and their evidence, 72 hours after the last edit,
2. evidence of reports that were cancelled or refused, after 30 days. The report, its revisions, and its audit events stay, and an audit event `evidence.expired` is added,
3. encrypted files that no longer have an entry, and temporary files.

If the clean-up fails, for example on a full phone, reports and SOS still work and the next start tries again.

`EvidenceRetention` keeps the evidence of every other report:

- A report that waits, or that expired without reaching anyone, keeps it. This phone may have the only copy.
- A receipt for a report does not cover its files. A file has a receipt of its own, but until now only from phones. Once a server confirms files, that can be added to this rule (MEDIA-004).

The 30 days are a starting value until the deploying organisation sets its schedule.

**Before anything is deleted by its age, `beginUnknownTimes` runs.** A time before 2026 comes from a clock that was wrong by years. What has such a time begins to age now, when the clock is right again: drafts, messages of others, reports of this phone that wait, and what a member said. The signed message itself never changes. Nothing is counted while the clock is wrong.

A clock that is ahead by years cannot be recognised. An unfinished draft, and messages of others, are deleted then. Reports and SOS of this phone are not, and go on when the clock is right.

Folders of unreadable storage are deleted after 30 days.

## Only One at a Time

The app without a screen, which Android starts to send what waits, uses the same file. Before the app with a screen opens the storage, it ends that work and waits until the file is closed, 3 seconds at most. After that both have it open for a moment. The work is never cut off, because half a change could then keep the file locked. Each waits up to 5 seconds for the other one (`busy_timeout`), and every change is one transaction. So nothing is lost or half written.

## Safety Rules

- Incident revisions are append-only. SQL triggers reject every update, and every delete except the cancellation described above.
- Inbox and outbox can be written in one transaction when a received envelope needs a receipt queued immediately.
- Outbound delivery state updates are explicit and do not imply authority acknowledgement.
- Audit events are append-only at the repository level. Each event written by `AuditLog` contains the hash of the one before it. Backend verification of that chain is still to come.
- A saved draft cannot return to `editing` or be overwritten by a late autosave.
- Several drafts can be `editing` at the same time. A new emergency always starts its own draft, so what it says is never mixed with an older report. "My reports" lists every unfinished one.
- The place of a draft is stored as in its message, with accuracy, time, and source, see `docs/protocol/positions-v1.md`. A draft of an earlier version has only words, and they stay. A position that is rounded is never stored exactly, also not in the draft.
- A draft is stored with the first answer after its kind. A sign that was pressed by mistake leaves nothing behind.
- A photo or video that the camera finished while the system closed the app belongs to the draft that was changed last before that. It is never added to another report. If that draft is gone, the file is deleted at the next start.
- Unfinished drafts and their evidence are deleted 72 hours after the last edit, the next time the app starts. Saved reports are not affected.
- Peer checkpoints and sync cursors are scope-aware so future sync code can avoid cross-organisation leakage.

## Migration Notes

Schema version is currently `14`.

- Version 2 added the draft and evidence tables and left the version 1 tables unchanged.
- Version 3 added `logical_clocks`, the incident links, and `outbound_messages.logical_counter`, and allowed deleting a cancelled report. Existing rows are kept. Every step can be repeated, because the app may be closed during an upgrade.
- Version 4 added `message_receipts`, the two state columns of `outbound_messages`, and the triggers that ask for a receipt. No earlier version could store a proven state, because nothing ever left a phone.
- Version 5 added `battery_samples`. Existing tables are unchanged.
- Version 6 added `unsigned_incidents`. Existing tables are unchanged.
- Version 7 added `trusted_devices` and `refused_sessions`. Existing tables are unchanged.
- Version 8 added the two columns for the locked copy and the table `refused_messages`, and gave `inbound_messages` its new key. No earlier version received messages, but rows that exist are kept.
- Version 9 added `bytes` and `hops_made` to `inbound_messages`, and two indexes. The columns are calculated for messages that are already there.
- Version 10 added `inbound_ways`. Each report of others that is already there gets one way, from the time when it arrived.
- Version 11 added `described_files` and `carried_files`, and an index for descriptions of files. Photos of reports that another phone has already are described at the next connection.
- Version 12 added `sync_commands` and `sync_subjects`. Existing tables are unchanged.
- Version 13 added `public_records`. Existing tables are unchanged. `trusted_devices` and `refused_messages` still allow the word `revoked`, which no version ever wrote and nothing reads any more.
- Version 14 added `saved_maps`. Existing tables are unchanged.
- Places for the map came without a new version, because they are rows of `public_records`. An earlier app did not keep them. So the bookmark also has the number of the reader (`StoredRecords.readerVersion`), and the first question of a newer app starts again from the beginning. The rows stay until the answer is there.
- No table says where this phone is. A mark on the map is gone when the app closes.
- Reports that version 2 only marked as saved are signed and queued at the next start, with their original time.

 Future migrations must preserve queued inbox/outbox state, immutable revisions, audit events, peer checkpoints, and sync cursors unless an explicit data migration and retention rule says otherwise.