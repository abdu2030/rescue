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

Invented alerts, the example authorisation, and the switch to other roles appear only in `development`. Everybody else could take them for real.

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
RESCUEMESH_SERVER_KEY_FILE=/a/folder/outside/of/the/repository/server-ed25519.pem
RESCUEMESH_CENTRE_ID=org_example
RESCUEMESH_CENTRE_KEY=<public half of the X25519 key, as base64url>
RESCUEMESH_JWT_SECRET=local-development-only
```

| Variable | In `development` | Everywhere else |
| --- | --- | --- |
| `RESCUEMESH_DATA_DIR` | `data`, which Git ignores | Required |
| `RESCUEMESH_SERVER_KEY_FILE` | Without it, a new key for each run, which no phone believes | Required |
| `RESCUEMESH_CENTRE_ID`, `RESCUEMESH_CENTRE_KEY` | Without them, the test centre of the app | The same in `staging` and `exercise`. Required in `production` |

`openssl genpkey -algorithm ed25519 -out server-ed25519.pem` makes a key for the server. The app must know its device id, see `docs/security/device-security.md`.

### App and Server Together

Start the server with the test key, then run the test that uses the real code of both:

```bash
flutter test --dart-define=RESCUEMESH_TEST_SERVER=http://127.0.0.1:3000 test/features/server_upload/real_server_test.dart
```

Without the address this test is skipped, also on GitHub.

`RESCUEMESH_JWT_SECRET` is required in production. Real values belong in a secret manager or CI/CD protected secrets, never in Git.

## Secret Handling

- Commit only `.env.example` files.
- Do not commit `.env`, `.env.*`, private keys, service-account files, production URLs with embedded credentials, real incident payloads, or personal data.
- CI rejects tracked `.env` files except examples.
- Production secrets must be injected by the deployment platform with least-privilege access.