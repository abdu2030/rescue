# Public Records v1

What the server tells everybody: alerts, blocked phones, emergency numbers, settings, drop points, places for the map, and which maps and languages can be downloaded. Nobody needs an account for it, because a warning is for everybody.

What only members of an organisation may know goes another way, see `synchronisation-v1.md`.

The rules are implemented twice: in `backend/src/public-records/` with `backend/src/protocol/public-records.ts`, and in `lib/features/public_records/`. Both read `docs/protocol/fixtures/public-records.v1.json` in their tests.

## The Idea

- **A record** is a message in the envelope of `message-envelope-v1.md`, signed with the key of the server. So a phone can check each one by itself, and later also one that came from another phone.
- **A subject** says what a record is about. A newer record about the same subject takes the place of the older one.
- **A cursor** is a bookmark. The phone sends it back, and gets only what came after it.

## Asking: `GET /api/mobile/reference`

| Parameter | Value |
| --- | --- |
| `type` | `public.records.pull.v1` |
| `after` | The last cursor. Left out the first time |

Nobody has to sign in, and the phone does not say which one it is. The server writes nothing down about the question.

```json
{
  "answer": {
    "type": "public.records.answer.v1",
    "after": "5d0c….17",
    "serverTime": "2026-08-05T09:00:00.000Z",
    "startsAgain": false,
    "changes": [
      { "subject": "alert/alert_bole_rain", "message": "<compact form as base64url>" },
      { "subject": "dropPoint/drop_old_school", "removed": true }
    ],
    "cursor": "5d0c….23",
    "hasMore": false
  },
  "signature": { "…": "…" },
  "serverKeys": "<compact form as base64url>"
}
```

The pages, the cursor, and `startsAgain` work as in `synchronisation-v1.md`: up to 100 changes and about 160 KB, only the latest record of each subject, and no error when a cursor does not fit any more. `serverKeys` is there only when there is such a record, see [Another Server Key](#another-server-key).

An answer that is not this is a refusal: `notValid`.

## The Envelope of a Record

| Field | Value |
| --- | --- |
| `trustLevel` | 4 |
| `audience` | `public`, with `regionId` when the content has one |
| `encryption` | `none` |
| `exercise` | As the server. Practice and real use never mix |
| `createdAt` | When it was published |
| `expiresAt` | Until when it counts: for an alert, a danger area, and a blocked road its end, otherwise ten years later |
| `logicalClock.counter` | Its number on the server. It is higher than that of all records before it |
| `hopLimit` | 7 for alerts and blocked phones, 0 for the others |
| `priority` | `critical` for an alert that is a danger to life, `urgent` for the other alerts and for blocked phones, `low` for the rest |

## Kinds of Records

| `payloadType` | Subject |
| --- | --- |
| `public.alert.issued.v1` | `alert/<alert id>` |
| `device.revoked.v1` | `device/<device id>` |
| `emergency.numbers.published.v1` | `numbers/<region id>` |
| `service.settings.published.v1` | `settings` |
| `courier.drop-point.published.v1` | `dropPoint/<drop point id>` |
| `download.published.v1` | `download/<download id>` |
| `place.published.v1` | `place/<place id>` |
| `server.keys.published.v1` | None. It is never one of the `changes` |

An unknown or missing field makes the content invalid, except in the settings. A text is one line, without spaces at its ends and without hidden signs such as those that turn the direction of writing. So a text shows what it is.

### Alerts

The words are those of the Common Alerting Protocol (ALT-001).

```json
{
  "alertId": "alert_bole_rain",
  "category": "flood",
  "source": "authority",
  "sender": "Addis Ababa Fire and Disaster Risk Management Commission",
  "regionId": "region_addis_bole",
  "area": "Bole, near the river",
  "headline": "Heavy rain tonight",
  "urgency": "expected",
  "severity": "severe",
  "certainty": "likely",
  "steps": ["Stay away from the river.", "Move to a higher floor."]
}
```

- `sender`, `area`, and `headline` have up to 120 signs, and a step up to 200.
- `category` is an `incidentType` of `message-envelope-v1.md`.
- `source` is `authority` or `organisation`. Whoever runs the server answers for it.
- `urgency` is `immediate`, `expected`, `future`, `past`, or `unknown`; `severity` is `extreme`, `severe`, `moderate`, `minor`, or `unknown`; `certainty` is `observed`, `likely`, `possible`, `unlikely`, or `unknown`. `extreme` and `severe` are a danger to life.
- `steps` has one to eight steps, the most important first.
- It began at `createdAt` and ends at `expiresAt`, at most 30 days later. After its end a phone never shows it as active, also without internet.
- **An alert of a practice server is a practice alert.** The app says so and never shows it in the official style.

### Blocked Phones

```json
{ "deviceId": "dev_0123456789abcdef01234567" }
```

- The server publishes it by itself, in the same transaction in which the phone is blocked. It says neither whose phone it was nor why.
- **What another phone does with it:** the blocked phone counts as the phone of a guest for it, whatever somebody compared before. The app says that an organisation blocked it.
- **Its SOS and its reports still travel.** So phones still connect to it, as they do with every stranger. They carry what it wrote as a guest, and give it no more than a guest gets. See "Signing Out, and Blocking a Phone" in `accounts-and-devices-v1.md`.
- As soon as phones tell each other something that needs a higher level than that of a guest, they must refuse it from a blocked phone.

### Emergency Numbers

```json
{
  "regionId": "region_addis_ababa",
  "regionName": "Addis Ababa",
  "numbers": [
    {
      "service": "ambulance",
      "number": "907",
      "source": "Ethiopian Red Cross Society",
      "isConfirmedByService": true,
      "checkedOn": "2026-08-01"
    }
  ]
}
```

- One to 20 numbers. `service` is `ambulance`, `fire`, or `police`. The row for calling shows the first one of each service.
- `regionName` has up to 80 signs, and `source` up to 120.
- `number` has 2 to 15 digits, with `+` before them or not. Signs such as `*` and `#` are refused, because some numbers with them change the settings of a phone.
- The app has a list built in. It uses the list of the server for the same region when that was checked on the same day or later. So an old list never replaces a newer one, and there are always numbers.
- The app opens the dialler with a number and never calls by itself.

### Settings

```json
{ "recordsEveryMinutes": 15, "changesEveryMinutes": 5 }
```

| Setting | From | To | Without it |
| --- | --- | --- | --- |
| `recordsEveryMinutes`: how often an open app asks for records | 5 | 1440 | 15 |
| `changesEveryMinutes`: how often an open app asks an organisation | 5 | 1440 | 5 |

- **The app has the limits built in**, so a wrong value can neither silence a phone nor wear out its battery. A value outside them counts as the nearest limit.
- **No setting can change anything about an SOS.**
- A phone ignores a setting that it does not know. So the server can use new ones before all phones have an update. The server refuses them, because a typing mistake should be noticed.

### Drop Points

Where somebody can hand over the reports that their phone carries (CAR-002). The app stores them for the courier runs. `name` has up to 80 signs, and `directions` up to 200.

```json
{
  "dropPointId": "drop_bole_station",
  "regionId": "region_addis_bole",
  "name": "Fire station Bole",
  "directions": "The blue gate behind the church",
  "latitudeE7": 89950000,
  "longitudeE7": 387900000
}
```

### Maps and Languages

What can be downloaded, and how to check it. The file itself does not come this way.

```json
{
  "downloadId": "download_map_addis_ababa",
  "kind": "map",
  "name": "Addis Ababa",
  "version": 3,
  "madeOn": "2026-07-24",
  "endsOn": "2027-01-24",
  "bytes": 48000000,
  "sha256": "<64 hexadecimal digits>",
  "path": "maps/addis-ababa-3.pmtiles"
}
```

- `kind` is `map` or `language`.
- A map also has `madeOn`, the day of the data in it, and `endsOn`, the last day on which phones still load it. `endsOn` is later than `madeOn`.
- A language also has `language`, such as `am`, and `approvedBy`: who approved the safety texts. There is none without that name (see "Safety texts" in `docs/design/design-system.md`).
- `path` is below `/api/mobile/downloads/` on the same server. It never leads to another one.
- How a phone loads, checks, and replaces maps is in `map-packages-v1.md`. Languages are not used yet.
- `madeOn` and `endsOn` were added to this version, and no new one was made, because no released app or server had used it for a map.

### Places for the Map

What everybody may see on the map (MAP-002, MAP-009).

```json
{
  "placeId": "place_meskel_shelter",
  "kind": "shelter",
  "regionId": "region_addis_kirkos",
  "name": "Meskel Square shelter",
  "latitudeE7": 90105000,
  "longitudeE7": 387613000,
  "source": "Addis Ababa Fire and Disaster Risk Management Commission",
  "confirmedAt": "2026-08-05T08:20:00.000Z",
  "note": "Enter from the stadium side.",
  "state": "open",
  "freePlaces": 60
}
```

| `kind` | Needs an end | Fields that only it has |
| --- | --- | --- |
| `shelter` | No | `state`: `open`, `full`, or `closed`. `freePlaces` can be left out, and is allowed only with `open` |
| `hospital` | No | None |
| `safePoint` | No | None |
| `hazard` | Yes | `radiusMeters`, from 10 to 50,000: how far the danger reaches around the point |
| `blockedRoad` | Yes | None |

- `source` is who says so, and `confirmedAt` when somebody made sure of it the last time. The app always shows both. A phone never believes a time after `createdAt`.
- `note` can be left out. `name` has up to 80 signs, `source` up to 120, and `note` up to 200.
- **A danger area and a blocked road need an end,** in the next 30 days. Otherwise people would stay away from a road for ever. After it they are gone from the map, also without internet. Whoever still needs one publishes it again.
- **Emergencies and teams are no kinds.** Everybody can read a record, and only members may know where these are. See "Where It Is" in `incident-changes-v1.md`.
- A shelter that is confirmed again is the same record with a new `confirmedAt`. After 6 hours the app says "Not confirmed lately".

## What a Phone Checks

An answer, before anything in it counts:

1. The `type` fits, and `after` is what the phone asked with.
2. The signature is from a server that this phone believes, see below.

Then each record by itself:

1. It is a complete message, and hash and signature are valid.
2. A server that this phone believes signed it.
3. Audience, encryption, trust level, and `exercise` are as above.
4. The content is complete, and its subject is the one that the answer names. So no record can take the place of another one.

What happens then:

| The record | What the phone does |
| --- | --- |
| Is good | It takes the place of what the phone has about the subject |
| Is of a kind that the app does not know | Nothing. After an update the app starts again and gets it |
| Is not good | Nothing. What the phone has about the subject stays, and all other records still count |

**All records of a page, what follows from them, and the cursor are stored in one transaction.** So a phone has the state before the page or the one after it, and never something in between.

What did not come again until `hasMore` is `false`, after the server had started again, is deleted.

## Another Server Key

The app believes one server, whose id is built in (`AppEnvironmentConfig.centreServerId`). When that server needs another key, nobody should have to wait until every phone has an update.

```json
{ "serverIds": ["dev_89abcdef0123456789abcdef"] }
```

- **Only the built-in key can publish this record.** A key that was added in this way cannot add another one. So whoever steals it gains nothing for later.
- It names up to four servers that the phone believes as well: for records, receipts, accounts, and organisations. It can never take away the built-in one. That needs an update of the app.
- The newest one counts, by `createdAt`. An older one never replaces it, so a stolen key cannot bring back the time when it still counted. An empty list takes back all that were named before.
- It is stored with the page, and counts from that moment on for everything that a server signs. The app reads it again when it starts.
- It stands beside the answer and not in it. So a phone that does not know the new key yet can read it first, and then believe the answer.

The steps: make the new key, publish its id with the old key, and then start the server with the new one.

## Publishing

Whoever runs the server publishes a record with a file:

```bash
npm run record -- alert.json
npm run record -- --remove alert/alert_bole_rain
```

```json
{
  "payloadType": "public.alert.issued.v1",
  "expiresAt": "2026-08-05T20:00:00.000Z",
  "payload": { "…": "…" }
}
```

- `expiresAt` is needed for an alert, a danger area, and a blocked road, and not allowed for anything else.
- A place cannot be confirmed in the future.
- The command refuses what the phones would not take. It writes a line with the subject into the audit list.
- For a map or a language, the file has to be in the folder for downloads before. The command adds its size and its hash, see "Publishing a Map" in `map-packages-v1.md`.
- There is no address for publishing. Nobody can do it over the internet.
- `device.revoked.v1` cannot be published or removed in this way. It follows from blocking a phone, which is for good.
- Seven days after the end of an alert, a danger area, or a blocked road, the server removes it from all phones.

## How the Phone Does It

`PublicRecordFetch` in `lib/features/public_records/` asks:

| What happens | What the phone does |
| --- | --- |
| The app is opened, or there is internet again | It asks, unless it did so less than 15 minutes ago |
| 15 minutes passed while the app is open | It asks |
| Android starts the closed app for another reason, see `synchronisation-v1.md` | The same |
| With "Use little mobile data" in a network that costs money | It asks once an hour, for one page |

- **With the app closed, the phone of a guest asks for nothing** while no report waits there. So an alert reaches only phones with an open app, until there are messages from outside that wake a phone.
- After a problem there are the same pauses as in `synchronisation-v1.md`. A phone for which an alert could not be fetched is no reason to start the closed app.

What the app does with it:

| Record | In the app |
| --- | --- |
| Alert | Up to two on the first page while they are active, a danger to life first. All of them under "Alerts" in the menu, until a week after their end. There the app also says when it asked the last time |
| Blocked phone | "An organisation blocked this phone" in the list of phones nearby. It cannot be compared |
| Emergency numbers | On the first page, in an SOS, and on the page about the numbers |
| Settings | They count from the next question on |
| Map | Under "Offline maps" in the menu. A person can save it, see `map-packages-v1.md` |
| Place | On the map, and in the list next to it, also when no map is saved |
| Drop point, language | Stored, and not shown yet |

## Fixture

`public-records.v1.json` holds one record of each kind, the exact answer to a phone that asks for the first time at the time `at`, and the same answer from a server with another key. `alertWords` has all words that an alert may use, so that both sides know the same ones. `places` has contents that are good, and some that both sides refuse. The keys are made from their labels as in the other fixtures. They are public and must never be trusted outside tests.

## Known Limits

- **A record comes only from the server.** AUTH-004 wants blocked phones to travel over the mesh too. The records are signed for that, and phones do not pass them on yet. A phone without internet does not learn that another one was blocked.
- The phone does not know where it is. So it shows alerts of all regions, and the emergency numbers of Addis Ababa.
- The state of a shelter is as old as the last answer of the server. Phones do not pass it on to each other yet.
- Whoever can read the connection, which means breaking `https`, could answer with an older answer of the server to the same question. Nothing in it would be invented, but the phone would not learn what is new.
- The list of blocked phones only grows. Each one needs about 600 bytes.
- An all-clear is a new record about the same alert, or removing it. A kind of its own comes with the alerts.
- Limits for each internet address belong in front of the server.
