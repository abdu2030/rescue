# RescueMesh Architecture Rules

These instructions apply to this repository.

## Mobile Module Boundaries

- Keep the Flutter application in the current root until a deliberate monorepo move is scheduled.
- `lib/app` is the composition root for app startup, theme wiring, and navigation.
- `lib/design_system` contains visual primitives only: tokens, components, spacing, status indicators, and accessibility-oriented UI helpers.
- `lib/features/<feature>` owns feature-specific presentation, state controllers, and any future domain/data contracts.
- `domain` code must remain pure Dart. It must not import Flutter, database drivers, HTTP clients, Firebase SDKs, or platform channels.
- `presentation` may depend on its own feature domain and the design system. It must not import feature `data` implementations.
- One feature must not import another feature's `data` or `presentation` folders. Cross-feature composition belongs in `lib/app` or a feature barrel export.
- UI must not call `MethodChannel` directly. Future native mesh transport must be isolated behind a package boundary before feature code consumes it.
- Do not create empty architectural folders. Add `domain`, `data`, or `core` modules only when there is real responsibility to place there.

## Safety Architecture

- Treat `docs/security/initial-threat-model.md` as the baseline for data classification, abuse cases, guest-mode limits, role and organisation scope, retention rules, and the official emergency services boundary.
- New features that collect, persist, sync, relay, export, or display operational data must either follow that document or update it in the same change.

## Device Security Contracts

- Treat `docs/security/device-security.md` and `lib/core/security/` as the baseline for device keys, local app lock, offline authorisation snapshots, grace periods, and registration shell behavior.
- Do not use hardware identifiers for device identity. Use generated opaque ids and keep signing seed material in secure storage only.

## Persistence Contracts

- Treat `docs/persistence/local-schema.md` and `lib/core/persistence/` as the baseline for local inbox/outbox, immutable incident revisions, audit events, peer checkpoints, and sync cursors.
- Persistence changes must preserve queued offline reports, truthful delivery states, immutable revision history, and organisation-scoped sync boundaries unless a documented migration says otherwise.

## Protocol Contracts

- Treat `docs/protocol/message-envelope-v1.md` and `docs/protocol/fixtures/` as the baseline message envelope contract for sync, mesh relay, backend submission, and receipts.
- New payload families must define a versioned `payloadType`, deterministic hash fixture, receipt-state behavior, and tests before feature UI depends on them.

## Design Contracts

- Treat `docs/design/design-system.md`, `lib/design_system/tokens/`, and `lib/l10n/` as the baseline for colours, type, spacing, icons, and texts.
- Texts that people read belong in `lib/l10n/app_en.arb`. Never add machine translations of safety texts. A native speaker approves each text of another language.
- After a visible change, look at the new pictures in `test/pictures/screens` before storing them.

## Safety UX Rules

- Preserve offline-first wording: never display "sent", "delivered", or "received" unless the corresponding durable acknowledgement exists.
- Keep emergency actions reachable, labelled, and at least 48dp high.
- Preserve the restrained civic-safety visual language. Avoid gradients, glassmorphism, decorative glow, and panic-inducing animation.

## Validation

Run these before finishing mobile refactors:

```bash
dart format lib test tool
flutter analyze
flutter test
dart run tool/check_architecture.dart
```
