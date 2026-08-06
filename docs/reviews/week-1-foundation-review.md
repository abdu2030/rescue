# Week 1 Foundation Review

Date: 2026-08-06
Scope: Day 1 through Day 7 foundation work on `main`.

## Architecture

- Mobile code is split into `app`, `core`, `design_system`, and feature modules. Feature presentation code does not import other feature private data or presentation layers.
- Backend code remains a small NestJS service with environment validation and message-envelope tests. It is kept separate under `backend/`.
- Platform-specific behavior is behind package APIs or core abstractions. The architecture checker still blocks direct `MethodChannel` use outside the transport package boundary.
- Day 7 adds app-level foundation state (`FoundationStatusController`) and a shell-level `FoundationStatusBar` so internet, mesh, sync, and queued outbound states stay visible across every role tab.
- Localisation is wired through Flutter's localization SDK with an initial English delegate. The structure is ready to replace in-code strings with generated ARB/localization assets later.
- Navigation uses Material 3 `NavigationBar` with always-visible labels and tooltips. Theme foundations standardize touch density, focus color, selection styling, tooltip timing, and 8px control radii.

## Data Durability

- The local persistence plan uses Drift with explicit SQL migrations, transactional inbox/outbox tables, immutable incident revisions, audit events, peer checkpoints, and sync cursors.
- Delivery states remain truthful: queued, sent-to-peer, gateway-acknowledged, authority-received, delivered, failed, and expired are separate states in the Day 4 protocol documentation and Day 5 persistence model.
- The current app shell does not mark an incident as officially delivered from connectivity alone. Day 7 only surfaces route/sync status and queued counts; it does not infer authority acknowledgement.
- SQLCipher is selected through `sqlcipher_flutter_libs`, but the repository still needs an implementation review once the database open hook and key derivation are wired into production persistence.

## Cryptography And Security

- Device identity uses generated opaque IDs, secure storage, and app-local key material instead of hardware identifiers.
- The Day 4 envelope defines payload hashes, signatures, encryption metadata, expiry, hop limits, schema versions, logical clocks, and receipt states.
- Offline authorisation is modelled as a bounded snapshot with explicit grace-period and revocation behavior; guest mode remains limited and must not unlock protected organisation data.
- Current cryptography choices are suitable for foundation scaffolding, but production readiness still depends on adding reviewed signing primitives, authenticated encryption implementation, key rotation policy, secure database-key derivation, and recovery flows.

## Accessibility And UX Foundation

- Base navigation preserves visible tab labels for faster recognition under stress.
- The foundation status bar is a live semantic region and uses text plus icons and color, so state is not represented by color alone.
- Touch target helper primitives are available for controls that need explicit minimum size guarantees.
- Theme defaults favour legibility and predictable controls over decorative styling.

## CI And Local Verification

Local verification for this Day 7 branch state passed on 2026-08-06:

- `dart format lib test`
- `flutter analyze`
- `flutter test test\app\foundation\foundation_status_test.dart test\widget_test.dart`
- `flutter test`
- `dart run tool\check_architecture.dart`
- `npm.cmd run format` in `backend/`
- `npm.cmd run lint` in `backend/`
- `npm.cmd run typecheck` in `backend/`
- `npm.cmd test` in `backend/`
- `npm.cmd run build` in `backend/`

Remote CI status checked through the GitHub Actions API on 2026-08-06:

- Run 5 for `bb0a968` (`docs(security): document device auth boundaries`) was queued: https://github.com/abdu2030/rescue/actions/runs/31124765783
- Run 4 for `d0dcc99` completed successfully: https://github.com/abdu2030/rescue/actions/runs/31031224316
- Runs 1 through 3 also completed successfully.

Day 7 has not been pushed yet, so remote CI has not run for these new commits.

## Follow-Up Risks

- Wire real connectivity, mesh, and outbox repository streams into `FoundationStatusController`; current Day 7 state is a shell-level visible baseline.
- Replace the hand-written localization delegate with ARB-generated localizations before adding more languages.
- Verify SQLCipher database-open behavior and key lifecycle on the Android reference-device matrix.
- Add Android build validation once Gradle startup time is under control in the local environment.
