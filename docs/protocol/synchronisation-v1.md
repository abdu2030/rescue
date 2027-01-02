# Synchronisation with an Organisation v1

A registered phone tells its organisation what changed, and asks what is new there. Both work in small steps, so a broken connection costs little, and nothing counts twice.

**Reports and SOS do not go this way.** They need no account and have `gateway-batch-v1.md`. What everybody may know, such as alerts, has `public-records-v1.md`. This way is only for members, see `accounts-and-devices-v1.md`.

The rules are implemented twice: in `backend/src/sync/` with `backend/src/protocol/sync-exchange.ts`, and in `lib/features/synchronisation/`. Both read `docs/protocol/fixtures/synchronisation.v1.json` in their tests.

## The Idea

- **A command** is a message in the envelope of `message-envelope-v1.md`, for one organisation, and signed by the phone that wrote it. Its content always names the person in `accountId`. The key of a phone stays the same when somebody else signs in there, so without the name a command of the first person could count as one of the second.
- **A change** is what the server tells everybody who may know it. It holds the signed message of its author.
- **A cursor** is a bookmark. The phone sends it back, and gets only what came after it.

## Sending: `POST /api/mobile/sync/push`

```json
{
  "type": "sync.push.v1",
  "pushId": "push_<32 hexadecimal digits>",
  "sentAt": "2026-08-05T09:00:00.000Z",
  "commands": [{ "commandId": "msg_<32 hexadecimal digits>", "message": "<compact form as base64url>" }]
}
```

- `commands` holds 1 to 20 commands. `commandId` is the `messageId` of the message. It comes only once in a push.
- `sentAt` is what the clock of the phone shows now. The server never believes it. It only calculates how long ago a command was written, see [Times](#times).
- An unknown field makes the push invalid.

The answer has one result for each command, in the same order, and each one names its command:

```json
{
  "answer": {
    "type": "sync.push.answer.v1",
    "pushId": "push_…",
    "deviceId": "dev_…",
    "serverTime": "2026-08-05T09:00:00.000Z",
    "results": [
      { "commandId": "msg_…", "outcome": "accepted", "at": "2026-08-05T09:00:00.000Z" },
      { "commandId": "msg_…", "outcome": "refused", "reason": "notAllowed" }
    ]
  },
  "signature": { "…": "…" }
}
```

**One refused command does not stop the others.** The status is 200 as soon as every command has a result.

| Reason | Meaning | What the phone does |
| --- | --- | --- |
| `notValid` | It cannot be read, hash or signature do not fit, or other content came under this number before | Never sends it again |
| `notAllowed` | It is from another phone or person, for another organisation, area, or kind of use, or the role is not enough | Never sends it again by itself. Role and areas can change, so the person may |
| `tooOld` | It expired before it arrived | Never sends it again |
| `notKnown` | This server does not know this kind of command | Keeps it, and tries again after a day. The server may be older than the app |

## Only Once

- The signing key together with `commandId` counts once. Whoever sends the command again gets `accepted` with the same time as before, and nothing happens a second time (SYNC-002). So a phone that did not hear the answer simply sends it again.
- That is also true after the command expired, and after the person left the organisation. It was accepted, so the server says so. It remembers the number for 30 days.
- A push as a whole is not remembered. A refused command gets a new look each time.
- All commands of a push, what they change, and the numbers that were used are written in one transaction and flushed to the disk before the answer leaves.

## What the Server Checks

First the phone: it is registered, it belongs to the person who is signed in, and nobody blocked it. Otherwise the whole push gets a refusal, and no command is looked at.

Then it checks each command by itself, in this order:

1. The kind is known. Otherwise `notKnown`.
2. It is a complete message, with this `commandId`, and hash, signature, and content are valid. Otherwise `notValid`.
3. It was signed by this phone, and written by the person who is signed in. So nobody else can send a command that they saw somewhere. It is for an organisation or an area of it and nobody else, for the same kind of use (`exercise`), and valid for 72 hours at most. `hopLimit` is 0. Otherwise `notAllowed`.
4. The number is new. Otherwise the earlier result, or `notValid` for other content.
5. It has not expired. Otherwise `tooOld`.
6. The person is a member of this organisation now, the role proves the `trustLevel` of the message, and it names the right [area](#areas). Otherwise `notAllowed`.
7. For an [assignment](#assignments): a coordinator or an administrator wrote it, and the person that it is for is a member and may read about this area. Otherwise `notAllowed`.

| Role | Proven `trustLevel` |
| --- | --- |
| `volunteer` | 2 |
| `responder`, `coordinator`, `administrator` | 3 |

The server asks for the role and the areas at this moment. What the phone was allowed without internet does not matter.

Last, it [writes down](#what-the-server-writes-down) what it did.

**These messages are readable** (`encryption.mode: unsealed`), because the server has to apply them. So they go only between a registered phone and the server, over `https`. No phone passes them on: `hopLimit` is 0, and phones refuse readable messages and messages for organisations from each other.

## Areas

An administrator can limit a member to areas of the organisation, 20 at most. An area is an id such as `region_addis_bole`. A member without any works for the whole organisation. That is how everybody begins.

- **A command says for which area it is**, in `audience.regionId`. Whoever has areas must name one of them. Whoever has none names none.
- So nobody speaks for a place that is not theirs. The server never has to believe where a phone says it is, and no phone tells where it is.
- The phone learns its areas from its signed authorisation, in `regionIds`.
- Coordinators and administrators with areas get what was said for these areas and for the whole organisation. Somebody who helps everywhere also helps there.
- When the areas of a member change, everything that they said for another area is `removed`. They say it again for the new one. What they were asked to do in an area that they lost is `removed` too.
- Areas limit what a person says and reads here. They do not limit an administrator, who could change their own.
- Who must never see the whole organisation is invited as a volunteer first, then gets the areas, and then an invitation for the higher role. It keeps the areas.

### Single Incidents

No command may name an incident in its audience, and the server refuses each one that does. The content says which one it is about. Only who works on an emergency, or leads in its area, may say something about it and read what others said. See `incident-changes-v1.md`.

## What the Server Writes Down

Every command that was accepted or refused gets a line in the audit list of `accounts-and-devices-v1.md`, in the same transaction as what it changes. There is no accepted command without its line.

- The line has the time, the person, the phone, the organisation, the kind, the `commandId`, and for a refused one the reason. **It never has what the command said.** So the list shows that somebody wrote about their availability, and not whether they can help.
- A command that comes again after it was accepted gets no second line.
- Of a command that cannot be read, is of an unknown kind, or is not signed right, the line says neither kind nor organisation, because nothing in it is proven. An organisation that does not exist is left out too.
- Of one phone, 20 refused commands in an hour are written down at most. So nobody can fill the list with nonsense.

The list knows more exactly than the phone why a command was refused. The phone hears less, so that nobody can find out from outside which organisations and areas there are.

| In the list | The phone hears |
| --- | --- |
| `notKnown` | `notKnown` |
| `notValid`, `numberUsed` | `notValid` |
| `otherPhone`, `otherPerson`, `otherAudience`, `otherUse`, `goesTooFar` | `notAllowed` |
| `tooOld` | `tooOld` |
| `notMember`, `roleTooLow`, `otherArea`, `readerNotMember`, `readerOtherArea` | `notAllowed` |

`goesTooFar` is a `hopLimit` above 0 or more than 72 hours.

## Times

Clocks of phones are often wrong, and without internet nobody corrects them. So the server calculates with differences:

- The age of a command is `sentAt` minus `createdAt`, and never negative. Both are from the same clock.
- It expired when its age has reached the time from `createdAt` to `expiresAt`.
- It was written at the time of the server minus its age. That is `writtenAt` in a change.
- **When `createdAt` is before 2026 and `sentAt` is not**, the clock was [wrong by years](message-envelope-v1.md#wrong-clocks) and is right now. Then nobody knows the age. What somebody said about an emergency stays true, so it counts as written now. Everything else is `tooOld`: nobody knows since when somebody can help, or whether a task is still needed.

The phone deletes old commands by the time of the server, which it knows from its authorisation. By its own clock, what still waits could look old because somebody set a wrong year for a moment.

A phone never sets its clock by `serverTime`. It may tell the person that the clock is wrong.

## Asking: `GET /api/mobile/sync/pull`

| Parameter | Value |
| --- | --- |
| `type` | `sync.pull.v1` |
| `organisation` | One organisation of this person. Otherwise the answer is the refusal `notAllowed` |
| `after` | The last cursor for this organisation. Left out the first time |

```json
{
  "answer": {
    "type": "sync.pull.answer.v1",
    "deviceId": "dev_…",
    "organisationId": "org_fire",
    "after": "5d0c….17",
    "serverTime": "2026-08-05T09:00:00.000Z",
    "startsAgain": false,
    "changes": [
      { "subject": "availability/acc_abeba", "accountId": "acc_abeba", "writtenAt": "…", "message": "<compact form as base64url>" },
      { "subject": "availability/acc_dawit", "removed": true }
    ],
    "cursor": "5d0c….23",
    "hasMore": false
  },
  "signature": { "…": "…" }
}
```

- **`subject`** says what the change is about. A later change replaces everything that the phone has about the same subject. `removed` means that there is nothing about it any more.
- **Only the latest change of each subject is there.** Whoever was away for a week gets where things stand, and not every step in between.
- `accountId` is the author, as the server proved it. `message` is the signed command, so its author can be checked too.
- The answer has up to 100 changes and about 160 KB. With `hasMore` the phone asks again at once, with the new cursor.
- A phone stores the changes and the cursor **in one transaction**. So after a crash it gets some changes again, and never misses one.
- A phone may get a change that it has already, also its own. That changes nothing.
- A change of a kind that the app does not know is stored and not shown, so it can be read after an update.

### Starting Again

The cursor is a text without meaning for the phone. When it does not fit any more, the server sends everything from the beginning and says `startsAgain: true`. That happens:

- the first time,
- when the role or the areas changed, because somebody else may be visible now,
- when somebody began or stopped to work on an emergency, because the same is true for what others said about it,
- when another person signed in on the phone,
- when the server lost its data, or had to go back to an older copy.

It is no error, so a phone can never get stuck with a broken cursor. What the phone has about this organisation and did not get again until `hasMore` is `false` is gone, and the phone deletes it then. Until then it keeps the old, because the connection can break in between.

### Who Gets What

Coordinators and administrators get the changes of everybody in the organisation, or in their [areas](#areas) when they have some. Everybody else gets what they wrote themself, also on their other phones, what is for them, such as their assignments, and what others said about an emergency while they work on it. What somebody wrote, they get for every area. The server decides that for every answer anew.

When the server says `notAllowed` for an organisation, the phone asks for a new authorisation. It deletes what it has from there only when the signed authorisation does not name the organisation any more.

## Why the Answers Are Signed

Both answers carry a signature of the server key over the canonical JSON of `answer`. A phone believes an answer only when:

1. the signature is from the server that is built into the app (`AppEnvironmentConfig.centreServerId`), or from one that this server named, see "Another Server Key" in `public-records-v1.md`,
2. `type` and `deviceId` fit,
3. it belongs to the question: `pushId` with the same commands in the same order, or `organisationId` and `after`.

So the page of a Wi-Fi network or another server cannot say that a command arrived, and cannot invent changes. Only a signed `accepted` counts as `received` for a command. Until then it is `queued`.

When something has no right form at all, there are no results, but a refusal as in `accounts-and-devices-v1.md`: `notValid`, `signInNeeded`, `notRegistered`, `deviceRevoked`, `notAllowed`, or `busy` with `Retry-After`. These are not signed, and no command is lost because of one.

## Kinds of Commands

| `payloadType` | Lowest level | Subject | Who may read it |
| --- | --- | --- | --- |
| `member.availability.changed.v1` | 2 | `availability/<account id>`, or `availability/<account id>/<region id>` for an area | Coordinators and administrators, and the person |
| `assignment.changed.v1` | 3, and only from a coordinator or an administrator | `assignment/<assignment id>/<account id of the reader>`, and `/<region id>` for an area | Coordinators and administrators, and the one person that it is for |
| `incident.changed.v1` | 2. A decision only from a coordinator or an administrator | `incident/<incident id>/<message id>`, and `/<region id>` for an area | Coordinators and administrators, whoever works on this emergency, and the writer. See `incident-changes-v1.md` |

### Availability

"I can help for the next 8 hours." A member says it for one organisation (VOL-001), and with areas for each area by itself.

```json
{ "accountId": "acc_abeba", "availableMinutes": 480 }
```

- From 0 to 10080 minutes, which is 7 days. 0 means "not any more".
- It counts from `writtenAt`. So it ends by itself, also when nobody has internet, and a wrong clock on the phone of the person changes nothing.
- The latest one counts. From the same phone that is the one with the higher `logicalClock.counter`, and from different phones the one with the later `writtenAt`. An older one that arrives later is `accepted` and changes nothing.
- The server keeps only the latest one. Nobody should be able to read when somebody was available in the past. The phone of the person keeps only the latest one too.
- When a person leaves the organisation, it is `removed`.

Skills and distance come with the page for it.

### Assignments

"Please check the bridge." A coordinator asks one member to do something.

```json
{
  "accountId": "acc_coordinator",
  "assignmentId": "task_<32 hexadecimal digits>",
  "assigneeId": "acc_abeba",
  "isOpen": true,
  "title": "Check the bridge",
  "place": "Bole, near the river",
  "incidentId": "inc_<32 hexadecimal digits>"
}
```

- `title` has up to 120 signs and `place` up to 200, as one line in the words of the coordinator. `incidentId` can be left out. Once it is there, it stays the same.
- `isOpen: false` ends it. Then the phone does not show it any more.
- **Its subject belongs to one reader and one area for ever.** So nobody else can get it by a later change. For two people there are two assignments.
- Which one counts is as for availability. Another coordinator can change it too.
- When the person leaves the organisation, it is `removed`.
- **The phone asks again before it shows one:** it is for this person, its signature and content fit, and the [authorisation](accounts-and-devices-v1.md) still allows the organisation and the area at this moment. After too long without internet it shows none.
- The app shows them on "Sending and updates". It cannot write or answer one yet, and says so.

## How the Phone Does It

`OrganisationSync` in `lib/features/synchronisation/` does all of this. One round has three steps, always in this order:

1. **Ask what this phone may do**, when its authorisation is older than an hour. So it learns first that it was blocked, or that an organisation is gone.
2. **Send what waits**, the oldest first, 20 at once.
3. **Fetch what is new**, one organisation after the other, page by page.

### When

| What happens | What the phone does |
| --- | --- |
| The app is opened, or somebody signs in | A round |
| Android says that there is internet now, or a better one | A round at once, also during a pause |
| The person says something new | Sends it at once |
| 5 minutes passed while the app is open | A round. The server can set another time, from 5 minutes to a day, see "Settings" in `public-records-v1.md` |
| The person presses "Update now" | A round, also during a pause. Only when the server asked for a pause with `busy`, the phone waits for it |
| The app is closed and something waits | Android starts the app without a screen as soon as there is internet, see below |
| The app is closed and nothing waits | The same once an hour, and every 12 hours with "Use little mobile data" |

Nothing of this happens without an account.

### After a Problem

- The phone leaves the server alone for 15 seconds, then 30, and so on up to 15 minutes, with up to 20% more or less, so that not all phones come back at once. `Retry-After` counts when it is longer, up to 15 minutes. The reports of `gateway-batch-v1.md` have the same pauses.
- **No command is lost because of a problem.** It stays `queued`, under the same number. `has_left` is written down before it leaves the phone. From then on the app says "not confirmed yet" and not "only on this phone".
- When the server refuses a whole push as `notValid`, the phone sends its commands one by one. So a broken one cannot hold up the others. It is tried again after a day.
- `signInNeeded` and `notRegistered`: nothing is sent until the person signs in again. `deviceRevoked`: the account and everything from its organisations is deleted from the phone.
- After a command that was `notAllowed`, and after an organisation that was `notAllowed`, the phone asks at once what it may do.

### Low Data

With the switch "Use little mobile data", and while Android says that the connection costs money (metered):

- By itself the phone only sends what waits. It fetches nothing.
- "Update now" is small: it sends, and fetches one page for each organisation, 160 KB at most. If there is more, the page says so.

In a network that costs nothing, such as most Wi-Fi networks, the switch changes nothing. When Android does not say what it is, the phone saves.

### Stopping

- **A round** can be stopped at any time. The connection is closed at once. What was stored stays, and the next round goes on there.
- **A command** can be taken back while `has_left` is not set. Then nobody else ever had it, and it is deleted. After that the person says something new instead, and the later one counts.

### Nothing Is Lost in Between

- The changes of a page and its cursor are stored in one transaction. Only the cursor that the question had can be replaced, so an answer that comes too late changes nothing.
- While the server starts again, each subject gets the number of the new beginning. When `hasMore` is `false`, everything with an older number is deleted in the same transaction. The number is stored with the cursor, so this also works when days lie between two pages.
- The results of a push are stored in one transaction. If the app ends before that, the phone sends the commands again and gets the same answer.
- What the phone has belongs to the person who fetched it. When they sign out, or somebody else signs in, it is deleted. Commands that wait are kept for 72 hours and only go out when the same person signs in again.

### With the App Closed

SRS 2.0 names WorkManager. The app uses `JobScheduler` instead, which is a part of Android and does this work for WorkManager too on every phone that the app supports (Android 8 and newer). So the app needs no further library.

- There is one job. Each time it ends, the phone decides when the next one is needed, or that none is. It needs a network that Android has tested, and it survives a restart of the phone. While the job runs, the phone does not plan another one, because Android would stop it.
- The job is also planned while the app is open and something waits, one minute later at the earliest. So nothing is forgotten when the battery is suddenly empty.
- The job starts the app without a screen, hands over the reports, does one round, and closes the storage again. If the app is there already, for example hidden, the job asks it to do the same.
- When the app is opened, it first ends the job, so that only one of them has the storage open. It waits 3 seconds for that at most, because an SOS must not wait. See "Only One at a Time" in `docs/persistence/local-schema.md`.
- An SOS that waits makes the job urgent (Android 12 and newer), so that Android does not put it off.
- Android decides in the end. While the phone lies still with its screen off, in battery saver, or when the maker of the phone restricts the app, it can take much longer than the 60 seconds of SYNC-001. After "Force stop" in the settings nothing runs until somebody opens the app.

## Limits

| What | Limit |
| --- | --- |
| Commands in one push | 20 |
| Size of a push | 512 KB |
| Size of one message, packed and unpacked | 16 KB |
| Commands from one phone | 200 in a minute |
| Questions from one phone | 200 in a minute, counted apart from the commands |
| Changes in one answer | 100, and no more after 160 KB |
| Size of an answer that a phone reads | 256 KB |

## Fixture

`synchronisation.v1.json` holds a push with one good command for an area and one refused command, the exact answer of the server at the time `at`, and the exact answer to a coordinator who asks for the first time. The keys are made from their labels as in the other fixtures. They are public and must never be trusted outside tests.

## Known Limits

- The app shows only the assignments of this person. What coordinators get about others has no page yet.
- Nobody can write, accept, or decline an assignment in the app yet. An open one stays until somebody ends it.
- An area is only an id. It has no name and no border on a map yet, and there is no list of the areas of an organisation. An administrator who mistypes one makes a new area that nobody else has.
- Nobody can read the audit list over the internet yet, and nothing deletes its lines.
- "The latest one counts" fits only where one person decides. What several people say about one emergency has rules of its own, see `incident-changes-v1.md`. Two coordinators who change the same assignment without knowing of each other do not see that yet.
- Cursors count in the storage of one server. After going back to an older copy of the storage, numbers that were given before are given again. The server notices that only while the cursor is ahead of it. So whoever restores a copy must also delete the row in `sync_feed`, and then all phones start again.
- The server can read these messages, and so can whoever runs it.
