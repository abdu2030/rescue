# Environments

RescueMesh has four supported environments: development, staging, exercise, and production.

## Environment Purposes

| Environment | Purpose | Data policy |
| --- | --- | --- |
| `development` | Local implementation and emulator testing. | Mock or local-only data. No real incident data. |
| `staging` | Pre-release integration testing. | Sanitized test data only. |
| `exercise` | Controlled drills and demonstrations. | Exercise-labelled data. Must not be mixed with production. |
| `production` | Real operational deployment. | Protected data, audited secrets, and truthful delivery states only. |

`production` cannot pass reports on yet, because there is no coordination centre with a key. The other three lock reports with a test key, see `docs/security/device-security.md`.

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

## Backend Configuration

The NestJS backend reads runtime environment variables:

```bash
RESCUEMESH_ENV=development
PORT=3000
CORS_ORIGINS=http://localhost:5173,http://localhost:3000
RESCUEMESH_JWT_SECRET=local-development-only
```

`RESCUEMESH_JWT_SECRET` is required in production. Real values belong in a secret manager or CI/CD protected secrets, never in Git.

## Secret Handling

- Commit only `.env.example` files.
- Do not commit `.env`, `.env.*`, private keys, service-account files, production URLs with embedded credentials, real incident payloads, or personal data.
- CI rejects tracked `.env` files except examples.
- Production secrets must be injected by the deployment platform with least-privilege access.