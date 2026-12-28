# RescueMesh Mobile Architecture

The current Flutter app is intentionally kept at the repository root. The SRS target monorepo (`apps/mobile`, `apps/api`, `packages`) should be handled later as a repository migration, not mixed with this UI refactor.

## Current Module Tree

```text
lib/
  main.dart
  app/
    app.dart
    router/
    theme/
  design_system/
    tokens/
    components/
  l10n/
  features/
    alerts/
    assignments/
    delivery_tracking/
    diagnostics/
    emergency_home/
    emergency_numbers/
    incident_reporting/
    mesh_status/
    offline_maps/
    onboarding/
    settings/
packages/
  rescue_device/
  rescue_mesh_transport/
```

`packages/rescue_device` is a Flutter plugin of this project. It is the only place that talks to Android about free space, battery, network, and permissions, that opens settings pages, the dialler, and the share sheet, and that turns silent mode on and off. `device_reading.dart` is pure Dart, so `domain` code may use it.

`packages/rescue_mesh_transport` reaches phones nearby. `mesh_transport.dart` is pure Dart and holds `MeshTransport`, the only thing that the app knows about a radio. `NearbyTransport` is the first implementation. It uses Nearby Connections of Google Play services, because that works with Bluetooth and Wi-Fi without internet. Android permissions and problem numbers of Google stay inside the package.

- `AppServices` chooses the transport. Wi-Fi Direct or BLE becomes another implementation of `MeshTransport` and changes nothing else.
- A phone without current Google Play services gets the state `missingService`. The app says so and works as before. Handing a report over without a radio follows later in the plan.
- `checkRadio` starts the search for a moment and stops it. Only this shows whether the permissions are complete and the radio starts. It uses a service name of its own, a random name for the phone, and refuses every connection.

## Dependency Direction

- `main.dart` depends only on `app/app.dart`.
- `app` composes feature entry points through feature barrel exports and owns global navigation.
- `design_system` owns reusable visual primitives and contains no incident, assignment, alert, map, or mesh business rules.
- `l10n` holds every text that people read. `presentation` and `app` use it, `domain` does not. See `docs/design/design-system.md`.
- `features/*/presentation` renders UI and forwards intent to controllers.
- `features/*/domain` is pure Dart and owns feature concepts. It cannot import Flutter or infrastructure packages.
- `features/*/data` implements domain contracts and owns persistence, API, and native adapters. `incident_reporting/data` is the first: it owns encrypted drafts, the evidence vault, and camera, microphone, and file access.
- `diagnostics` answers "Is this phone ready?" and builds the diagnostic report. `app` measures the phone every 15 seconds while the app is visible, and shows the same result in the status line. A change in the storage leads to a measurement at once, so the number of waiting reports is never an old one.
- `RescueShell` in `app` has a navigator of its own above the bar at the bottom, so pages keep the bar and the SOS key. An SOS and a new report cover the bar, because nobody should leave them by accident.
- `app` puts features together on one page: Help gets the emergency numbers and the band of an active SOS as widgets, and the SOS page gets the numbers and the state of silent mode. So no feature imports the pages of another one.
- `AppSettings` in `app` keeps the display and the side of the SOS key. The menu only shows them and says what was chosen.
- `alerts/domain` decides if an alert may look official and if it is still active. `app` gives the page its alerts. Until phones can receive any, these are invented examples in development builds only.
- `app` creates `IncidentReportingStorage` once and passes it to the report flow, so presentation code never imports `data`.

## Current Refactor Decisions

- The large generated UI file was split in place instead of moving the project under `apps/mobile`, because the existing Flutter build is rooted here.
- No database, HTTP, Firebase, or platform-channel code existed at the time, so no data repositories were created during this refactor.
- Incident reporting received a controller and immutable draft entity because it already had cohesive flow state.
- Delivery tracking received a pure Dart event entity; presentation maps delivery stages to icons so Flutter stays out of domain code.

## Future ADR Candidates

- Whether and when to migrate to the SRS monorepo layout.
- State-management choice once persistence and sync are introduced.
- Whether `packages/rescue_mesh_transport` needs Wi-Fi Direct or BLE as well, for phones without Google Play services.
