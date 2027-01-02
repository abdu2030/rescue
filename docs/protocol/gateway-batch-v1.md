# Handing Reports to the Server v1

A phone with internet hands over its own reports and those that it carries for others. The server stores each one once and answers with the signed receipt of the coordination centre. The receipt goes back to the writer in the same answer, or over other phones.

The rules are implemented twice: in `backend/src/gateway/` with `backend/src/protocol/gateway-batch.ts`, and in `lib/features/server_upload/` with `lib/core/protocol/gateway_batch.dart`. Both read `docs/protocol/fixtures/gateway-batch.v1.json` in their tests.

## Request

`POST /api/mobile/gateway/batch`, as JSON:

```json
{
  "batch": {
    "type": "gateway.batch.v1",
    "batchId": "bat_<32 hexadecimal digits>",
    "messages": ["<compact form as base64url>"]
  },
  "signature": { "algorithm": "ed25519", "keyId": "…", "publicKey": "…", "value": "…" }
}
```

- `messages` holds 1 to 20 messages in the compact form of `message-envelope-v1.md`, locked as between phones.
- `signature` is made with the device key of the phone that uploads, over the canonical JSON of `batch`. It proves which device brings the reports, and that nobody changed the batch. It says nothing about the reports. Those have the signature of their writer.
- There is no time in the request. Clocks of phones are often wrong, and somebody who repeats a request only gets the same answer.
- A request has no other fields. An unknown one makes it invalid.

## Answer

```json
{
  "type": "gateway.answer.v1",
  "batchId": "bat_…",
  "results": [
    { "outcome": "received", "receipt": "<compact form as base64url>" },
    { "outcome": "refused", "reason": "notAllowed" }
  ]
}
```

`results` has one entry for each message, in the same order. One refused message does not stop the others.

| Status | Meaning | What the phone does |
| --- | --- | --- |
| 200 | Every message has a result | Checks and keeps the receipts, and goes on |
| 400 | This is no batch | Waits 15 minutes |
| 401 | The signature does not fit | Waits 15 minutes |
| 409 | The same `batchId` came with other content | Waits 15 minutes |
| 413 | More than 512 KB | Waits 15 minutes |
| 429 | Too many messages in this minute | Waits as long as `Retry-After` says, 15 minutes at most |
| 5xx, or no answer | The server has a problem, or the internet broke off | Tries again later with the same `batchId` |

A redirect, a page that is no answer, or any other status is not believed. In many networks a sign-in page answers in place of the server.

## What the Server Takes

It checks each message by itself, in this order:

1. It is a complete message in the compact form, and locked. Otherwise `notValid`, or `notAllowed` for one that everybody could read.
2. It is an SOS, a report, a correction, or a cancellation for an incident, locked for the centre of this server, from the same kind of use (`exercise`), signed as a guest, and valid for 72 hours at most. Otherwise `notAllowed`.
3. It has not expired, or its clock was [wrong by years](message-envelope-v1.md#wrong-clocks). Otherwise `tooOld`.
4. Hash and signature fit. Otherwise `notValid`.
5. It is new, or the same as the one that is here. Other content under the same number, and a second beginning of the same incident, are `notValid`.
6. The writer has sent fewer than 100 SOS and fewer than 100 other messages in 72 hours. Otherwise `full`. The two are counted apart, so many corrections never stop an SOS.

- **Whether a phone was blocked does not matter**, neither for its own reports nor for those that it brings. Both need no account, see `accounts-and-devices-v1.md`.
- **The number of hops does not matter.** The server is the goal, so it also takes a copy that no phone would pass on any more. It does not store the number.
- **The server cannot read the reports.** It has no key of the centre. It sees what every phone that carries them sees.
- **Photos and recordings cannot be handed over yet.** Their descriptions are refused as `notAllowed`, because a receipt would say that the file is here. The app does not offer them.

## Only Once

- **A report:** the signing key of the writer together with `messageId` is stored once, however many phones bring it. All of them get the same receipt, byte for byte (SYNC-002).
- **A request:** the server keeps the results for 24 hours, under a hash of the device and the `batchId`. It does not store the `batchId`, because with it everybody could try which device fits the hash. A phone that did not hear the answer sends the same batch again and gets the same answer. That does not count towards its limit.
- **Together:** the messages, their receipts, and the answer are written in one transaction and flushed to the disk before the answer leaves. So a receipt never exists for a report that a power cut deleted.
- A phone uses a `batchId` again only for exactly the same messages.

## The Receipt

A `message.receipt.v1` with the state `received`, as described in `message-envelope-v1.md`. It is signed by the key of the server with `trustLevel` 4, addressed to the writer, and valid for 72 hours and 7 phones.

- `received` means that the coordination centre has the locked report. It does not mean that somebody has read it, or that help is coming.
- A phone believes it only from the device id that is built into the app (`AppEnvironmentConfig.centreServerId`), and only about the message that it handed over. TLS alone is not enough, because whoever controls the address could otherwise confirm reports.
- **For its own report** the phone keeps the receipt as the proof, and before it the step `uploaded`.
- **For a report of somebody else** it carries the receipt back to the writer over other phones. It then signs no `uploaded` of its own, because that would say less and would tell who was near whom.
- When an answer is not believed, nothing changes. The report stays on the phone and goes on travelling. It is uploaded again after a pause like a refused one, and does not hold up the others.

## Limits

| What | Limit |
| --- | --- |
| Messages in one batch | 20 |
| Size of a request | 512 KB |
| Size of one message, packed and unpacked | 16 KB |
| Messages from one phone | 200 in a minute |
| Messages of one writer | 100 SOS and 100 others in 72 hours |
| Size of an answer that a phone reads | 256 KB |
| Time that a phone waits | 15 seconds for the connection, 60 seconds in all |

The limits for a phone and a writer protect against mistakes, not against an attack, because anybody can make new device keys. Limits for each internet address belong in front of this server, before it is reachable from the internet.

## When a Phone Hands Reports Over

- Only when the build has an address of a server and a key of a centre. A production build has no key yet, so it uploads nothing.
- While the app is open, and during an SOS also with the screen off. With the app closed, Android starts it without a screen as soon as there is internet, see "With the App Closed" in `synchronisation-v1.md` (SYNC-001). That is also for reports that another phone handed over in the meantime.
- The most important first, and only messages of the same priority in one batch. So an SOS is not held up by a report that comes with it.
- A report waits here for its turn as between phones: 10 seconds after an SOS, so that it can still be taken back, and at most 5 reports in 24 hours.
- After a problem the phone waits 15 seconds, then twice as long each time, up to 15 minutes. Each pause is up to 20 % shorter or longer, so that not all phones come back in the same second.
- A new SOS is tried at once in spite of a pause, one time. Better internet ends the pause.
- Without internet the phone does not try. Android says when there is some, and the phone looks by itself every 30 seconds too.
- The battery level changes nothing here, because these messages are small. Only phones nearby get less from an almost empty phone.
- A refused message is offered again after 15 minutes, then less often, up to every 8 hours. With the app closed the phone does not remember how often that was, so it asks once an hour. Phones nearby still get it.

## Fixture

`gateway-batch.v1.json` holds a request with an SOS, a report, and the description of a photo, and the exact answer of the server at the time `at`. The keys are made from their labels as in the other fixtures. They are public and must never be trusted outside tests.

## Known Limits

- The server takes reports from everybody, because an SOS needs no account. So it also takes false ones, up to the limits above.
- The server knows the internet address of a phone, and which device uploads. It stores neither. But reports that came in one batch have the same time of arrival, so whoever reads the storage can see that one phone brought them together.
- A phone whose storage was damaged locks a report once more. If the server has the first copy already, it refuses the new one, and the writer gets the answer only when another phone brings it back.
- A phone that carries a report goes on carrying it after the server has it, until it expires. It does not hand it over a second time.
- The app was tested together with a server on the same computer, not with phones, not with the app closed, and not over the internet. There is no public server yet.
