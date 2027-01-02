# Environments

RescueMesh has four supported environments: development, staging, exercise, and production.

## Environment Purposes

| Environment | Purpose | Data policy |
| --- | --- | --- |
| `development` | Local implementation and emulator testing. | Mock or local-only data. No real incident data. |
| `staging` | Pre-release integration testing. | Sanitized test data only. |
| `exercise` | Controlled drills and demonstrations. | Exercise-labelled data. Must not be mixed with production. |
| `production` | Real operational deployment. | Protected data, audited secrets, and truthful delivery states only. |

`production` cannot pass reports on yet, neither over other phones nor over the internet, because there is no coordination centre with a key. The other three lock reports with a test key and believe a test server, see `docs/security/device-security.md`.

The page "Access for organisations" needs the address of a server and its id. So `production` does not have it yet.

Invented alerts and the switch to other roles appear only in `development`. Everybody else could take them for real.

## Flutter Configuration

The mobile app reads compile-time values through Dart defines:

```bash
flutter run --dart-define=RESCUEMESH_ENV=development --dart-define=RESCUEMESH_API_BASE_URL=http://10.0.2.2:3000
flutter run --dart-define=RESCUEMESH_ENV=staging --dart-define=RESCUEMESH_API_BASE_URL=https://staging-api.example.invalid
flutter run --dart-define=RESCUEMESH_ENV=exercise --dart-define=RESCUEMESH_API_BASE_URL=https://exercise-api.example.invalid
flutter run --dart-define=RESCUEMESH_ENV=production --dart-define=RESCUEMESH_API_BASE_URL=https://api.example.invalid
```

Supported `RESCUEMESH_ENV` values are enforced by `lib/app/config/app_environment.dart`.

`RESCUEMESH_API_BASE_URL` has no default. Without it, the app uploads nothing and says nowhere that it could. Outside of `development` the address must begin with `https`. With a wrong one the app does not start, so that nobody finds out in an emergency.

## Backend Configuration

The NestJS backend reads runtime environment variables:

```bash
RESCUEMESH_ENV=development
PORT=3000
CORS_ORIGINS=http://localhost:5173,http://localhost:3000
RESCUEMESH_DATA_DIR=data
RESCUEMESH_DOWNLOADS_DIR=data/downloads
RESCUEMESH_SERVER_KEY_FILE=/a/folder/outside/of/the/repository/server-ed25519.pem
RESCUEMESH_CENTRE_ID=org_example
RESCUEMESH_CENTRE_KEY=<public half of the X25519 key, as base64url>
RESCUEMESH_OFFLINE_GRACE_HOURS=72
```

| Variable | In `development` | Everywhere else |
| --- | --- | --- |
| `RESCUEMESH_DATA_DIR` | `data`, which Git ignores | Required |
| `RESCUEMESH_DOWNLOADS_DIR` | `downloads` in the folder above | The same. The files of maps, which everybody may load |
| `RESCUEMESH_SERVER_KEY_FILE` | Without it, a new key for each run, which no phone believes | Required |
| `RESCUEMESH_CENTRE_ID`, `RESCUEMESH_CENTRE_KEY` | Without them, the test centre of the app | The same in `staging` and `exercise`. Required in `production` |
| `RESCUEMESH_OFFLINE_GRACE_HOURS` | 72, from 0 to 720 | The same. How long a phone goes on after its authorisation ended |

`openssl genpkey -algorithm ed25519 -out server-ed25519.pem` makes a key for the server. The app must know its device id, see `docs/security/device-security.md`.

### The First Administrator

Nobody can sign in before there is an organisation. After `npm run build`, and with the same variables as the server:

```bash
npm run organisation -- "Fire brigade" admin@example.org
```

It prints a code for this address, which works once within seven days. See `docs/protocol/accounts-and-devices-v1.md`.

### Telling Everybody Something

Alerts, emergency numbers, and the other public records are published with a file, with the same variables as the server:

```bash
npm run record -- alert.json
npm run record -- --remove alert/alert_bole_rain
```

See "Publishing" in `docs/protocol/public-records-v1.md`. Outside of `production` every alert is a practice alert.

For a map, put the file into `RESCUEMESH_DOWNLOADS_DIR` first, and then publish this with the same command:

```json
{
  "payloadType": "download.published.v1",
  "payload": {
    "downloadId": "download_map_addis_ababa",
    "kind": "map",
    "name": "Addis Ababa",
    "version": 3,
    "madeOn": "2026-07-24",
    "endsOn": "2027-01-24",
    "path": "maps/addis-ababa-3.pmtiles"
  }
}
```

See "Publishing a Map" in `docs/protocol/map-packages-v1.md`. This repository has no real map. The [pmtiles tool](https://docs.protomaps.com/pmtiles/cli) makes one from the free map of the world:

```bash
pmtiles extract https://build.protomaps.com/<day>.pmtiles addis-ababa.pmtiles --bbox=38.62,8.82,38.98,9.12 --maxzoom=15
```

- `<day>` is one of the last days, such as `20270101`. It is also `madeOn`.
- Addis Ababa needs 8 MB. Only this area is loaded, and not the whole world.
- The data is from OpenStreetMap, under the ODbL. The app names it on the map and among the licences.

A place on the map is published in the same way, see "Places for the Map" in `docs/protocol/public-records-v1.md`.

### App and Server Together

Two tests use the real code of both. They start the built server by themselves, with a key, data, and a port of their own, and delete all of it at the end. Node 22 or later has to be in the `PATH`:

```bash
cd backend && npm ci && npm run build && cd ..
flutter test --dart-define=RESCUEMESH_TEST_BACKEND=backend/dist test/app/real_server_test.dart test/app/bad_line_test.dart
```

- `real_server_test.dart` goes through reports, accounts, synchronisation, and alerts once.
- `bad_line_test.dart` breaks the line between the two in every way, kills the server in the middle of its work, and sets clocks wrong. It also loads a map over such a line. Its random days can be continued with `--dart-define=FIRST_DAY=3 --dart-define=DAYS=5`. A day takes about half a minute.

Without `RESCUEMESH_TEST_BACKEND` both are skipped. On GitHub they run in a job of their own.

### What the Server Stores

Both files are in `RESCUEMESH_DATA_DIR`, and a copy needs both. The folder for downloads has only what somebody put there.

| File | Content |
| --- | --- |
| `gateway.sqlite` | Locked reports as they arrived, and answers for phones that ask again |
| `accounts.sqlite` | Organisations, accounts, phones, the audit list, what members told their organisations, and the public records |

After going back to an older copy of `accounts.sqlite`, delete the row in its table `sync_feed`. Then all phones ask for everything again, see `docs/protocol/synchronisation-v1.md`.

Real values belong in a secret manager or CI/CD protected secrets, never in Git.

## Secret Handling

- Commit only `.env.example` files.
- Do not commit `.env`, `.env.*`, private keys, service-account files, production URLs with embedded credentials, real incident payloads, or personal data.
- CI rejects tracked `.env` files except examples.
- Production secrets must be injected by the deployment platform with least-privilege access.