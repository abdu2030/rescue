# Session Between Two Phones v1

When two phones connect, they agree on secret keys, prove to each other which device they are, and say what they can do. Then they find out which messages one of them is missing, and hand them over. Everything after the keys is encrypted.

**No independent expert has checked this yet.** The app says so on the page "Nearby phones" (NFR-019). The sentence stays until a review is done.

## What Is Used

RescueMesh has no cryptography of its own for this. It joins two published designs:

| Part | Source |
| --- | --- |
| Keys and encryption | Noise Protocol Framework, revision 34, `Noise_XX_25519_ChaChaPoly_SHA256` |
| Proof of the device inside the handshake | The Noise handshake of libp2p: the signing key of the device signs the Noise key |
| Comparing a short number | "Numeric Comparison" of Bluetooth |
| Library | `org.signal.forks:noise-java:0.1.1`, the copy that Signal keeps. MIT licence, in `assets/licences` |

- The library runs in Kotlin, in `packages/rescue_mesh_transport`. `NoiseSessionTest` checks it against the published test vector for this pattern, byte for byte.
- The keys of Noise are new for each connection, and stay in memory. So somebody who records the radio today and steals a phone tomorrow still cannot read the recording (forward secrecy, PEER-007).
- We found no published review of the library itself. A review of RescueMesh must include it.

## Messages

Each message is one byte with the version, `1`, and then one Noise message. The two phones have the roles "first" and "second". The one with the greater random name is first, whichever phone asked for the connection.

| Number | From | Text inside |
| --- | --- | --- |
| 1 | first | Empty |
| 2 | second | Proof (96 bytes), promise (32 bytes) |
| 3 | first | Proof (96 bytes), number (32 bytes) |
| 4 | second | Number (32 bytes) |
| - | both | What the phone can do, see below. Each phone sends it as soon as it has checked the proof of the other one, so these two can cross |

- The prologue of Noise is `RescueMesh session 1, <network>`. The network is the environment, so an exercise cannot speak with real use.
- **Proof:** the public device key (32 bytes) and an Ed25519 signature (64 bytes) over `rescuemesh-session-key-v1:` and the Noise key of the same phone. It fits this connection only. Nobody can use it again elsewhere.
- **Promise:** SHA-256 over `rescuemesh-promise-v1:` and the number that follows in message 4.
- A proof with one of the seven weak Ed25519 keys is refused. A signature that anybody can write fits them. The same check protects reports.
- No version of the app is released yet. Until then this version number stays 1, and two phones need the same build. After the first release, every change of this order needs a new number.
- Messages 2 and 3 are encrypted. Somebody who only listens learns no device, role, organisation, or battery level (PEER-003).

## What a Phone Can Do

After the proof, and never before (PEER-003), each phone sends the canonical JSON of these fields:

| Field | Value |
| --- | --- |
| `type` | `session.capabilities.v1` |
| `messageVersions` | The versions of the message envelope that it reads |
| `takes` | The payload types that it takes over from other phones |
| `maxMessageBytes` | The largest message with its payload, unpacked. At least 1024, because every phone must be able to take an SOS |
| `maxChunkBytes` | The largest piece of a photo or recording that it checks and keeps at once, `262144`. `0` means that it takes none |
| `battery` | `enough`, `low` below 20 %, `critical` below 10 %. A phone that charges has enough. Left out when it is not known |
| `space` | `enough`, `low` below 500 MB, `critical` below 200 MB. Left out when it is not known |

- `takes` holds the five kinds of locked messages about an incident and `message.receipt.v1`. A phone whose storage does not work leaves out what it cannot store. A full phone leaves nothing out, because it can make room for an SOS. Public alerts are missing, because no phone can check yet that an organisation wrote one. A phone must not say more than it does, or others would send for nothing.
- Between two phones, the smaller limit counts. A phone sends only what the other one takes.
- These are claims. They help to choose, and never prove that something was taken. Only a signed receipt does that.
- Battery and space are rough, because exact numbers would help to follow a phone.
- Phones without a common message version part with the reason `otherVersion` (PEER-004). So does a proven phone whose text cannot be read.
- Unknown fields, unknown payload types, and unknown levels are ignored, so a later version can add some. At most 2048 bytes and 32 names per list are read.
- It is said once for each connection. A connection ends after 15 minutes at the latest, so the answer is never older.

**Role and organisation are not in it.** Only phones of the same organisation may see them (PEER-003). A phone could say them only to somebody who has proved the same membership, and nothing can prove that before an organisation registers devices. So every phone nearby counts as a guest, trust level 0. Registration brings a message of its own for this.

The example with its hash is in `fixtures/session-capabilities.v1.json`.

## Which Messages Are Missing

A phone never sends everything it has. It offers a list of short ids, and the other phone asks for what it does not have (MESH-001). Both directions work alike and at the same time. Every text is canonical JSON.

| `type` | From | Fields | Meaning |
| --- | --- | --- | --- |
| `session.offer.v1` | The phone that gives | `count`, `digest`, `first` | "I can give you this many messages. These new reports are critical." |
| `session.show.v1` | The phone that asks | `from`, `parts` | "Show me your list from this place on." |
| `session.list.v1` | The phone that gives | `from`, `to`, `ids` | The list between two places, up to 100 ids, the most important message first |
| `session.ask.v1` | The phone that asks | `ids` | "I do not have these. Please give them to me." |
| `session.skip.v1` | The phone that asks | `ids` | "I got these from another phone. You need not give them to me any more." |

- **Id:** the first six bytes, as base64url, of SHA-256 over `rescuemesh-inventory-v1:`, the handshake hash of Noise, and the canonical JSON of `[keyId, messageId]`. The key of the sender is in it, so nobody can hide a message by using its number for another one. The hash of the conversation is in it, so a list is worth nothing in another conversation, and nobody can prepare two messages with the same id. If two messages have the same id by chance, the next connection has other ids.
- **Digest:** the first 16 bytes, as base64url without `=`, of SHA-256 over all ids of the list, sorted and joined. A phone whose own list has the same digest needs nothing more. That is the usual case when two phones meet again.
- **Parts:** the radio is slow. Two phones measured about 2 KB in a second in each direction, so a list of 3000 ids took 16 seconds. When the list needs more than one message, the phone that asks once sends `parts` of its own list. The first letter of an id tells its part, so there are 64, in the order of the base64url alphabet. Each has four letters: the first three bytes of SHA-256 over the ids in it, sorted and joined. The other phone then leaves out all ids in parts that are the same. `to` says where the rest of the list begins, because places are left out.
- **What is newer:** a message never changes. A correction or a cancellation is a message of its own, so a phone that has only the report is missing it, and asks for it alone.
- **New messages:** the list only grows during a connection. When a phone gets one more message, it makes a new offer, and the other phone asks for the list from the place it knows. None of these texts is longer than 2 KB, so nothing waits long behind a list.
- **A new SOS overtakes the list:** an offer names up to 20 new critical reports in `first`. Descriptions of files and receipts are never in it, because they help only a phone that has the report. When there are more, these are the ones that came last. The other phone asks for them at once, also when it has seen only the beginning of a long list. So a new SOS needs two short texts, however much is still missing. `first` is left out when there is none, and naming more ids than the list grew by is an error.
- **In the list** are only messages that may leave the phone now and that the other phone takes: locked, or a receipt that the other phone may carry, not expired, with hops left, not cancelled, their waiting time over, of a kind in `takes`, and not larger than `maxMessageBytes`. A phone that has nothing to give says nothing.
- A message that a coordinator has confirmed is not offered any more. `uploaded` does not stop it, because that is only the word of another phone.
- A receipt of a phone that this one only carries is offered to nobody but the writer. Its own receipts for files and uploads, and what the coordination centre says, are offered to every phone. See "How a Receipt Comes Back" in `message-envelope-v1.md`.
- A phone asks for at most 180 messages at the same time, the most important first. It asks for more when these have arrived, see "A Fair Share".

## Handing a Message Over

The phone that was asked gives one message, as the compact form of `message-envelope-v1.md`, and waits for the answer before the next one. A text that begins with the byte `0x78` is a message, and one that begins with `{` is JSON.

| `type` | From | Fields | Meaning |
| --- | --- | --- | --- |
| `session.answer.v1` | The phone that got it | `id`, `here`, `receipt` | "It is stored here", with a signed receipt in the compact form, or "I did not store it". A receipt does not get a receipt. Without `id`, and with `here` false: "I cannot read that" |

- **Order:** before each message, the phone looks for the most important one that was asked for. First come those that it named in `first`, the latest offer before the earlier ones. Then it goes by priority, and with the same priority a report goes before the description of a file, and that before a receipt. So a new SOS waits for one message at most. The largest report needed 5 seconds between two phones.
- **What is equally important** goes in the order of the ids, and these are different in each conversation. So phones that have the same messages do not all begin with the same one, see "The Same Message From Several Phones".
- **Before the first byte leaves,** the phone notes the attempt in its storage. Then a report cannot be removed without a trace any more, see `docs/persistence/local-schema.md`.
- **Before it is stored,** the other phone checks everything it can without opening the message:

| Reason | When |
| --- | --- |
| `notValid` | It cannot be unpacked or read, the hash or the signature is wrong, a field is missing or unknown, the device ids do not fit the key, or its writer used the number of a message or of an incident for something else before |
| `notAllowed` | A readable report, another kind of message, a rank above guest that nobody can prove, practice mixed with real use, a message that lives longer than 72 hours, one for another audience than its kind has, one without the number of its incident, or one that this phone wrote itself |
| `tooOld` | It has expired. Never for one from a clock that was wrong by years, see [Wrong Clocks](message-envelope-v1.md#wrong-clocks) |
| `full` | Its writer has used its share, or this phone is full of messages that matter more, see "A Fair Share" |
| `failed` | The storage did not work |

- A receipt that tells its writer nothing new is refused too, as `notNeeded`. That happens all the time between honest phones, so nobody counts it.
- The phone keeps only how often each reason happened, never the message or the phone. The answer does not name the reason, so it does not help somebody who tries.
- **A refused message does not end the connection.** Otherwise somebody could write a message that one phone accepts and another one refuses, and so keep two honest phones apart.
- **A message that unpacks to too much** is refused before it is unpacked further. At most 16 KB of it come over the radio, and unpacking goes in small pieces and stops at 16 KB, far below the 1 MB that MESH-009 allows. So the memory stays flat, and the next message is read as usual.
- **The receipt** says `relayed`. The phone that gave the message checks it: right message, signed by the device of this connection, addressed to the author. Only then "1 phone nearby is carrying it" appears. If the phone was only a carrier, it keeps the receipt for the author.
- When the connection ends before the answer, the state is `failed` with the reason that the other phone may have it. It is offered again at the next meeting. A phone that already has the message does not ask for it, or answers with its first receipt.
- After 40 seconds without an answer, the connection ends with `silent`.
- **After a refusal,** the phone does not offer this message to the same phone for 15 minutes, then for 30, and so on up to 8 hours. Other phones get it at once. The pauses are kept in memory, and a restart of the app ends them.
- **An SOS goes first, then the radio gets more power.** Another power needs a new start of the radio, which ends all connections for about 15 seconds. So a phone that is connected when an SOS begins or ends waits 20 seconds with that, or until nobody is connected any more. The SOS leaves after its 10 seconds, over the connection that is already there.

A phone is turned away with `otherVersion` when it says what no phone would say: a list that nobody asked for, a request for something that was not offered, the same place of the list twice, a word that it does not need what was never offered, an offer without anything new, a message that nobody asked for, a second message before the answer to the first, or an answer to nothing. Texts with an unknown `type` are ignored, so a later version can say more.

The table `peer_checkpoints` is not used for this. It would be a list of all phones that were ever nearby, and the digest does the same without it.

The example with its hashes is in `fixtures/session-inventory.v1.json`. The last text of `conversation` is a real answer with a signed receipt. `later` has an offer with a new SOS, the answer to a message that cannot be read, and what a phone says when it got that SOS from a third one.

## Photos, Videos, and Recordings

Their descriptions are messages like all others, see `message-envelope-v1.md`. The files follow after all messages, in two sizes (MESH-006, MEDIA-005):

- **A piece** has 256 KB. It is what a phone checks against the signed hash, stores, and never needs again.
- **A part** has 1 to 16 KB. It is what goes over the radio at once.

| `type` | From | Fields | Meaning |
| --- | --- | --- | --- |
| `session.files.v1` | Both | `pieces` | "I have so many pieces of these files, from the first one on." Up to 100 files, by the id of the description. A later number replaces an earlier one, and `0` takes it back |
| `session.fetch.v1` | The phone that asks | `id`, `from`, `length` | "Give me this part of the file." It is inside of one piece |
| `session.wait.v1` | The phone that gives | `id` | "You cannot get this file from me now." A new `session.files.v1` tells when that is over |

The answer to `session.fetch.v1` is no JSON: the byte `0x70`, the six bytes of the id, `from` as four bytes with the highest first, and then the data.

- **One part at a time.** The phone asks for the next part only when it has the last one. So nothing large waits inside of the radio, where a new SOS could not pass it.
- **One part over all connections.** They share one radio. So a phone asks only one other phone at a time for a part, and gives only one phone a part at a time. They take turns. The turn ends when the part arrives, when the other phone asks for the next one, or after 2 and 1.2 seconds.
- **An SOS stops files everywhere.** While a new critical message is on its way with one phone, no part is asked for or given on any connection, for 10 seconds at most. With three connections full of videos at 2 KB in a second, an SOS was on the next phone after 0.7 to 2.8 seconds. Without these two rules it needed up to 5.4.
- **Messages first.** No part is asked for or given while a message is on its way or wanted, in either direction (MESH-002). After a phone has named a new critical message, it gives no part for up to 3 seconds, so that the other phone can ask for it.
- **The size of a part** begins with 1 KB. It doubles when a part needed less than 250 ms, and halves when it needed more than 600 ms. In a test without a radio, with 2 KB in a second, a new SOS was on its way in less than 2 seconds during a video, from either phone.
- **The pieces come in their order.** So one number says how far a file came. It is stored after each piece, and belongs to the file, not to a phone. After a break, any phone with more pieces can go on with the next one.
- **A piece that has begun stays in memory** when the connection ends, for up to three files. The next phone goes on in the middle of it, so `from` can be anywhere. A piece needs more than two minutes over Bluetooth, and many people pass each other faster. It is checked when it is complete, so a wrong beginning costs one piece. It is lost only when the app is closed.
- **A phone passes on what it has,** also before the file is complete.
- **Every piece is checked** before it is stored. A wrong one is thrown away and asked for again. After three wrong pieces of a file, the phone does not ask the same phone for it for 15 minutes, then for 30, and so on up to 8 hours. The same happens when no answer comes for 40 seconds, or when the piece could not be stored.
- **At the end** the phone reads the whole file once more and compares its hash. When a piece got damaged on the phone itself, the transfer goes back to it. When all pieces are right and the whole is not, its writer signed something wrong: the file is deleted and never asked for again.
- **Several phones** never give the same piece at the same time. The phone asks only one of them for each file.
- **Which file first:** by priority. Then one that has begun goes before a new one.
- **Low battery or little space (MESH-007).** Below 20 % and without a charger, a phone takes back what it said about its files and asks for none. With less than 500 MB of free space, it asks for none, and still gives its own. A piece that has begun may end. The phone looks every 30 seconds, and goes on by itself.
- **A crowd:** a conversation that is only about files does not count as busy. So its phone gives up its place when another one waits, see "When a Phone Is Turned Away", and the file goes on later.
- One phone gets the same file at most four times in one conversation. Otherwise somebody could empty the battery of others.

A phone is turned away with `otherVersion` when it asks for a file that it was not told about, for parts of two pieces at once, or for more than 16 KB, when it gives a part that nobody asked for or another length, or when it names more than 5000 files.

`file` in `fixtures/session-inventory.v1.json` is an example.

## What Travels No Further

The phone checks this when it makes its list and once more when it hands a message over (MESH-004). `message-envelope-v1.md` has the reasons.

| Message | What happens |
| --- | --- |
| Expired | Not given. Deleted before the next connection, with its file |
| Came over 7 phones, or over as many as its writer allowed | Stays, and is not given |
| A report that its writer cancelled, with its corrections | Stays, and is not given. The cancellation is. Its files are deleted |
| Written by a device that an organisation withdrew later | Stays, and is not given. Its files are deleted |
| Readable, or for another audience than its kind has | Never stored |

What stays is not offered. A cancelled message still counts as here, so the phone does not ask for it again, and it goes first when the phone needs room. A copy that came over 7 phones can be replaced by a better one, see the next part.

## The Same Message From Several Phones

A phone can be connected to three others, and all of them may carry the same reports. Each report must be there once (MESH-003, NFR-004).

- **What is the same:** the signing key and the message number. A message with both of them that is already here is not stored again, and the phone that brought it gets the first receipt again.
- **The ways:** the phone notes when a report arrived and over how many phones, for the first three times. It does not note which phone brought it, because that would be a list of who met whom. A way is an arrival, not a proof of another phone.
- **The best copy stays.** `hopsMade` can differ between two copies, and nobody signed it. The phone keeps the copy with the lowest number, so a report travels as far as it can.
- **A copy that may not travel on** counts as missing when another phone offers the same message. If the new copy is no better, the phone does not ask the same phone for it again for 15 minutes, then for 30, and so on up to 8 hours.
- **Different content under the same number** is refused as `notValid`, and the first one stays. So is a second SOS or report of the same writer about the same incident. Somebody else who uses the number of an incident blocks nobody: the rule counts only for the same signing key.
- **Phones share the work.** A phone asks everybody for what is missing. As soon as one of them has given a message, it tells the others with `session.skip.v1`. They give everything in another order, so they rarely give the same message at the same time. In a test without a radio, with 2 KB in a second for each connection, one phone got the same 150 messages from three others. Before, they handed over 450 messages in 45 seconds. Now it is 162 in 20 seconds.
- **A message may cross with the word** that it is not needed any more. It is taken like every other one, but only once, and it counts for the limit of the phone that gave it. At most 20 may come on top of that limit.
- A phone with an earlier version ignores `session.skip.v1` and gives everything that it was asked for. That costs only radio.

An SOS usually has several ways, because everybody who has it gives it at once. A normal report often has only one, because the phone that is second does not have to give it.

## A Fair Share

Every phone nearby is a guest that nobody has checked. So no single one may take all the time or all the room (MESH-010).

| What | Limit |
| --- | --- |
| Messages that this phone takes from one phone | 200 in a minute, also when it connects again. The last 20 are kept for messages that the other phone called critical |
| SOS of one writer that are not cancelled | 3. The newest ones stay |
| Reports of one writer | 15, which is 5 a day for the 3 days that a report lives |
| All messages of one writer, without receipts | 100 |
| Receipts of phones that say the same about one message | 3 |
| Answers of the coordination centre about one message | 1, the latest |
| Descriptions of files of one writer | 20 |
| Files of one writer | 64 MB together |
| All messages of others | 10,000, less than 200 MB (NFR-015) |
| All files of others | What the messages leave of 200 MB |

- **The writer's own phone waits too.** The sixth report in 24 hours leaves when the first of the five before it is 24 hours old. The page of the report says so, with the time, and that an SOS is right when somebody is in danger. An SOS never waits for this, and neither do corrections and cancellations.
- **A full phone makes room.** What goes first: cancelled reports, then the lowest priority, then receipts before reports, then what ends sooner. If the new message itself would be the first to go, it is refused as `full`. So an SOS always finds room among normal messages.
- **Files make room for messages,** never the other way round. When the room gets less, the files of the least important reports are deleted first.
- **Almost no battery or space.** When one of the two phones is below 10 % and does not charge, or the one that gets messages has less than 200 MB, only critical messages and receipts are given (MESH-007). This also holds for the own reports of the person. "Is this phone ready?" says so. Below 20 % only photos and recordings stop.
- The limits count a device key, not a person. See "Known Limits".

## The Short Number

Both phones show six digits: the first four bytes of SHA-256 over `rescuemesh-comparison-v1:`, the handshake hash of Noise, the number of the first phone, and the number of the second phone, as a number modulo 1,000,000.

- A phone in the middle has two connections with two different hashes. The promise stops it from trying numbers until both people see the same digits. It is right once in a million connections.
- After people compared the number, the phone keeps the device key. From then on the proof alone is enough, and nobody has to compare again.
- Without comparing, the connection is protected against listening, but not against a phone in the middle. An SOS may still pass over it, because it is signed and must reach strangers too.

## When a Phone Is Turned Away

| Reason | When | What the other phone gets |
| --- | --- | --- |
| `otherVersion` | The first byte is not `1` | The single byte `1`, so that it can say the same |
| `otherVersion` | No common message version, or a proven phone says something that cannot be read | What this phone can do, so that it can see the same |
| `notProven` | A message is damaged, a signature is wrong, or a promise is broken | Nothing |
| `blocked` | The person saw another number | Nothing |
| `silent` | Not everything was said within 10 seconds, or the connection ended | Nothing |
| `failed` | This phone could not do its part | Nothing |

- The page gives the reason in plain words. The phone keeps only how often each reason happened, never which phone it was (PEER-004).
- A phone that is turned away loses its place and is asked again only after a pause.
- What a phone wrote and nobody has read yet may need at most 256 KB. The length of each message is checked before it is decrypted: at most 256 bytes during the proof, 2 KB for what it can do, and about 16 KB for messages. Together with the 10 seconds, a stranger cannot fill the memory, or hold a place without a proof.
- One device has one place, also under two random names.
- A phone that has said nothing for 20 seconds gives up its place when another one waits. Two phones that have exchanged everything are silent, so a crowd gets its turn (MESH-007). Without anybody waiting, the connection stays.

## Trust

| State | Meaning | Who changes it |
| --- | --- | --- |
| None | A stranger with a proven device key. May connect | - |
| `compared` | A person saw the same number on both phones | The person |
| `blocked` | A person saw another number. Turned away | The person, who can allow it again |

**A phone that an organisation blocked is no state of its own.** This phone learns it from the server, see "Blocked Phones" in `public-records-v1.md`. Then the other phone counts as the phone of a guest, whatever the person decided before: it may connect, its SOS and reports are carried, and the app says that it was blocked. Nobody on this phone can undo that. A person can still turn it away after they saw another number.

There are no certificates of an organisation yet, so no phone can prove to another one that it belongs to one.

## Known Limits

- A phone that connects learns the device key of this one, also when it is a stranger. So somebody with this app can recognise a phone again, although its random name changes. Signed reports show the same key. Turning the search off is the only protection.
- The random name changes every 15 minutes, and connections end for a moment then. When Android lets the phone sleep deeply with the screen off, clocks stand still and the change can be late. It then happens at the next contact with another phone.
- A phone that has a message can see whether another one offers it too. So it learns that this phone met somebody who carried it.
- A device key costs nothing. Somebody with an app of their own can invent thousands of writers with 3 SOS each, and so fill a phone with false SOS. The limit for each phone slows this down to 200 in a minute, and only for each of the three places. A real end needs devices that an organisation has registered.
- Any writer can call a report critical, and any phone can call a message critical in its offer. The limits for each writer and each phone count these too.
- When a phone gives up a message to make room, its receipt is already on the way. The writer may still read "1 phone nearby is carrying it". The app never says more than that, and other phones get the report too.
- Who saves more than 15 reports in 72 hours waits so long for the last ones that they end before their turn.
- A full phone refuses a normal message only after it came over the radio.
- A video of 20 MB needs about three hours at 2 KB in a second. So most videos travel only when phones are near each other for a long time, or when the radio is faster. Text always goes first, and a photo of 300 KB needs about three minutes.
- A phone that carries a file learns its size, and so can guess whether it is a photo or a video.
- The receipt of a phone goes over one carrier. When that one never meets the writer, the page shows fewer phones than there are. That is the price for no history of who was near whom.
- Any phone can sign that it uploaded a report. So the page says that the coordination centre has not confirmed it yet, until the centre itself does.
- A phone that carries the answer of the coordination centre does not act on it. It goes on carrying the report and its files until they expire, also when the centre has them or refused them. It only does not upload the report again.
- A phone that keeps a later answer of the centre asks for the earlier one of another phone once, because the list does not say what is in a message. Then the pause after a refusal begins.
- Two phones with thousands of different messages need many minutes, and keep their places for that time. After 15 minutes they part, and others get a turn.
- Two phones can hand over the same message at the same moment. It is stored once, and the second time costs only radio.
- The number of ways says little about how many phones carry a report. A phone that comes later and has the same report is not asked for it, and one phone with a better copy can count twice.
- A dishonest phone can lower `hopsMade`. Its copy is then kept as the best one and travels further than its writer wanted, until it expires.
- A phone whose clock is more than 72 hours behind writes reports that others refuse as too old, unless it is wrong by years, see [Wrong Clocks](message-envelope-v1.md#wrong-clocks).
- When somebody cancels a report that another phone has just asked for, that phone does not get it and is not told why.
- A report that was cancelled early may never reach the coordination centre. Then the centre gets only the cancellation, with the number of the incident and the reason.
- A phone that has not met the cancellation yet goes on passing the report. The cancellation follows it, but it can be late.
- Phones do not tell each other which ones were blocked. Each one has to ask the server.
- When only one phone is around, somebody can guess that the old and the new name belong together, because one appears when the other disappears.
- If the storage cannot be read, blocked phones are not recognised. Strangers must still be able to pass an SOS on.
- The number proves the phone, not the person who holds it.

## Tests

- `NoiseSessionTest.kt`: published test vector, messages that were changed, repeated, or cut, another environment, and speaking out of turn.
- `phone_handshake_test.dart`: both roles, versions, broken promises, devices that a person turned away, and that nothing is said before the proof.
- `phone_capabilities_test.dart`: the example, later versions, and texts that no phone would send.
- `phone_talk_test.dart`: a phone that writes more than anybody can read.
- `inventory_message_test.dart`: the example, and texts that no phone would send.
- `attached_file_test.dart`: the example of a description, and the largest one.
- `file_exchange_test.dart`: five breaks without a piece sent twice, a new SOS during a video, damaged pieces, a low battery, little space, several phones, a silent phone, and phones that break the rules.
- `files_between_phones_test.dart`: 20 MB with five breaks and closed apps, what the centre opens, damage on the phone itself, wrong hashes, the room for files, cancellations, and expiry, with real storage and keys.
- `message_exchange_test.dart`: what two phones ask for, long lists, a new SOS that overtakes them, limits, an almost empty battery, a message that unpacks to 15 MB, handing over, three phones that share the work, copies that may not travel on, and phones that break the rules.
- `fair_share_test.dart` and `sender_quota_test.dart`: the limits and pauses themselves.
- `stored_message_stock_test.dart`: which messages may leave the phone.
- `message_transfer_test.dart`: what is checked before a message is stored, every reason for a refusal, how a full phone makes room, the ways and the best copy of a message, numbers that were used twice, what travels no further, cancelled or over 7 phones, and that the SOS of a blocked phone does travel.
- `carried_receipts_test.dart`: who may carry which receipt, what replaces what, forged answers of the centre, and what a carrier forgets.
- `passing_on_test.dart`: an SOS travels over two phones and its receipts come back, the same SOS arrives from three phones at once, and the centre answers over a phone that never had the SOS, with real storage and keys. Only the radio is missing.
- `phone_links_test.dart`: who gets a place, and who gives it up.
- `session_proof_test.dart`: proofs, weak keys, and a fixed example of the six digits.

Run the Kotlin tests with `./gradlew :rescue_mesh_transport:testDebugUnitTest` in `android`.

## Sources

- https://noiseprotocol.org/noise.html
- https://github.com/libp2p/specs/blob/master/noise/README.md
- https://www.bluetooth.com/blog/bluetooth-pairing-part-4/
- https://github.com/signalapp/noise-java
