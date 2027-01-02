# RescueMesh

RescueMesh is an offline-first emergency-response mobile app with a companion NestJS backend that takes reports from phones.

## Project Layout

- `lib/` - Flutter mobile application.
- `backend/` - NestJS API service.
- `docs/architecture/` - mobile module boundary rules.
- `docs/process/` - Git and review workflow.
- `docs/testing/` - supported Android and reference-device matrix.
- `.github/` - CI, pull request template, and issue templates.

## Mobile Commands

```bash
flutter pub get
dart format --set-exit-if-changed lib test tool
flutter analyze
flutter test
dart run tool/check_architecture.dart
```

Run against a specific environment:

```bash
flutter run --dart-define=RESCUEMESH_ENV=development --dart-define=RESCUEMESH_API_BASE_URL=http://10.0.2.2:3000
```

## Backend Commands

The backend needs Node.js 22.16 or newer, because it stores reports with the SQLite of Node.

```bash
cd backend
npm ci
npm run lint
npm run typecheck
npm test
npm run build
```

Copy `backend/.env.example` to `backend/.env` for local backend development. Never commit real secrets.

## Setup Documents

- Git workflow: `docs/process/git-workflow.md`
- Environments: `docs/environments.md`
- Android matrix: `docs/testing/android-device-matrix.md`
- Initial threat model: `docs/security/initial-threat-model.md`
- Message envelope protocol: `docs/protocol/message-envelope-v1.md`
- Handing reports to the server: `docs/protocol/gateway-batch-v1.md`
- Maps without internet: `docs/protocol/map-packages-v1.md`
- Local persistence schema: `docs/persistence/local-schema.md`
- Device security model: `docs/security/device-security.md`
- Emergency numbers and their sources: `docs/security/emergency-numbers.md`