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
    account/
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
    position/
    public_records/
    server_upload/
    settings/
    shared_incidents/
    synchronisation/
packages/
  rescue_device/
  rescue_map/
  rescue_mesh_transport/
```

`packages/rescue_device` is a Flutter plugin of this project. It is the only place that talks to Android about free space, battery, network, and permissions, that opens settings pages, the dialler, and the share sheet, that turns silent mode on and off, that reads the compass and measures the position, and that gets `geo:` links from other apps. `device_reading.dart` is pure Dart, so `domain` code may use it.

`features/position` decides when the phone measures where it is, see `docs/protocol/positions-v1.md`. `PositionFinder` is the only class that asks `PositionReader` of `rescue_device`. Each page that needs a position has its own `PositionSearch`, which ends with the page. The app tells the finder when it is on the screen. Other features show `PositionPart` and `PositionState` from its barrel export, and `core/position` has the values that go into messages.

`packages/rescue_map` draws a map that is saved on the phone. `map_look.dart` says what a map shows: a style, signs, places, and a camera. `RescueMapView` is the implementation with MapLibre Native for Android. No package of pub.dev was added for it, because those bring more than is needed, such as the location service of Google. Tests draw the same `MapLook` with `DrawnMap` in `test/support`.

`packages/rescue_mesh_transport` reaches phones nearby. `mesh_transport.dart` is pure Dart and holds `MeshTransport`, the only thing that the app knows about a radio. `NearbyTransport` is the first implementation. It uses Nearby Connections of Google Play services, because that works with Bluetooth and Wi-Fi without internet. Android permissions and problem numbers of Google stay inside the package.

- `AppServices` chooses the transport. Wi-Fi Direct or BLE becomes another implementation of `MeshTransport` and changes nothing else.
- A phone without current Google Play services gets the state `missingService`. The app says so and works as before. Handing a report over without a radio follows later in the plan.
- `startSearch` makes this phone find others and be found. Each environment is a network of its own, so an exercise never meets phones in real use. What happens with other phones arrives as `TransportEvent`s.
- Connections use `NON_DISRUPTIVE`, so that the library does not take the phone off its Wi-Fi or its headphones. Files and streams of the library are refused, only short messages arrive. Photos and recordings travel as such messages too, so the app decides what goes first.
- `secure_session.dart` is pure Dart too and holds `SecureSession`, the encryption between two phones. `NoiseSessions` is its implementation. The keys stay in Kotlin.

`NearbyPhonesController` in `mesh_status` decides when to search. Every change leads to one new look at what is true: the app appears or disappears, an SOS begins or ends, the person turns the search on or off, or Bluetooth or the permission changes. So the search comes back by itself. After a problem it tries again after 15 seconds, then less and less often, up to every 5 minutes.

| Profile | When | Radios | With the app in the background |
| --- | --- | --- | --- |
| `normal` | The app is open | Only those that need little battery | Stops |
| `exercise` | The app is open in the exercise environment | All | Stops |
| `urgent` | An SOS of this phone is active | All | Goes on |

- `PhoneLinks` keeps at most 3 connections (PEER-005). Another phone waits, and the one that waits longest is next. A phone that does not answer within 30 seconds loses its place. Of two phones that find each other, the one with the greater random name asks, and the other one asks only after 5 seconds of silence. A connected phone that is found at a new address has started its radio again, so it is asked at once when the old connection ends. If both ask at once, the attempt of the greater name goes on.
- Attempts come one after the other. The library keeps the address of a phone that left for about 50 seconds, and an attempt there blocks its queue for 10 seconds and more. So a phone that left is asked again only after a minute, or at once when it is found at a new address.
- The library gives one phone an address where it is found and another one when it asks (seen with two devices on 2026-12-28). `PhoneLinks` therefore tells phones apart by their random name, never by the address.
- `PhoneHandshake` lets both phones prove their device, as `docs/protocol/peer-session-v1.md` describes. `PhoneLinks` gives a phone 10 seconds for it and counts only phones that did it.
- As the last step, both phones send their `PhoneCapabilities`. What the app takes over is only in `StoredMessageStock.takes`. Whoever makes it store another kind of message changes it there. `core/device` turns battery and space into levels, for this and for "Is this phone ready?".
- After that, `MessageExchange` finds out which messages one of the two phones is missing. `StoredMessageStock` decides which messages may leave this phone, and `OutgoingMessages.give` checks it once more. Both use the same rules: `canBePassedOn` in `lib/core/protocol` for the message itself, and `mustStaySql` for what other messages say about it. Whether a message is the same as one that is already here is decided only in `storeAgain` and `storeInbound`, in the transaction that stores it, because two phones can bring it at the same moment. `PhoneTalk` is the conversation itself, from the first message on.
- `FileExchange` uses the time in which no message waits for photos and recordings. `FileSharing` holds what the conversations with all phones share: battery and space, and which phone gives which file. `StoredFileStock` joins `OutgoingFiles`, the files of this phone, and `CarriedFiles`, those of others. Only `CarriedFiles.add` stores a piece, and it checks it first.
- The limits against phones and writers that send too much are in two places. `fair_share.dart` counts what one phone gives in a minute and remembers which messages need not go between two phones for a while, only in memory. `SenderQuota` in `lib/core/protocol` says how much one writer may use. The outbox uses it for the reports of this phone, and the inbox for those of others.
- The random name changes after 15 minutes. The search begins again then, and the phones connect again.
- `KnownPhones` keeps which phones the person compared or blocked. `StoredKnownPhones` is the implementation with the encrypted storage.
- `urgent` starts a foreground service of the type `connectedDevice`, which Android requires for work with the screen off. The service only shows the notice. The search itself stays in Dart. The service ends with the SOS, or when the person removes the app from the list of open apps.
- WorkManager is not used for the search. It runs a task every 15 minutes at the earliest and at a time that Android chooses, so two phones would hardly ever search in the same minute. Sending to a server with the app closed needs only one phone, and there the scheduler of Android does fit, see below.
- A waiting phone gets its turn only when a connection ends. As soon as phones pass on reports, a finished exchange must end the connection.

## Handing Reports to the Server

`server_upload` hands reports to the coordination centre while there is internet, see `docs/protocol/gateway-batch-v1.md`.

- `ServerUploads` decides when and what: one small batch after the other, pauses after a problem, and what goes first. It knows the storage only as `UploadStock` and the server only as `CoordinationServer`.
- `StoredUploadStock` lists what may be uploaded. `OutgoingMessages.giveToCentre` checks each message once more, with the same rules as for a phone nearby except the number of hops.
- `ServerConnection` in `lib/core/network` is the only place in the app that opens an internet connection. It uses `HttpClient` of Dart, so no package was added. `HttpCoordinationServer` and `HttpAccountServer` say what goes over it.
- `account` signs in and registers this phone, see `docs/protocol/accounts-and-devices-v1.md`. `AccountKeeper` has the rules, one step after the other, so that a renewal never brings back an account that was signed out. `AccountController` keeps the page locked with `AppLockController`. Other features get only `OfflineAuthorisation` of `lib/core/security` when they need a role.
- `synchronisation` holds what a phone and the server of an organisation tell each other, see `docs/protocol/synchronisation-v1.md`. `OrganisationSync` decides when to send and to fetch. It knows the storage only as `SyncStock` and the server only as `SyncServer`. `UpdatesController` and its page show what waits and why.
- `shared_incidents` puts together what several members say about one emergency, see `docs/protocol/incident-changes-v1.md`. `IncidentPicture` calculates it from all changes each time, and nothing stores the result. The changes come from `SyncStock` and go back there as a `NewCommand`, so this feature has no storage and no server of its own. `LockedPage` of `account` covers its pages while the app is locked.
- `public_records` fetches what the server tells everybody, see `docs/protocol/public-records-v1.md`. `PublicRecordFetch` decides when to ask, `RecordsPage` checks an answer, and `StoredRecords` stores a page in one transaction. It makes the `PublicAlert`s of `alerts` and the lists of `emergency_numbers`, whose pages know nothing of a server. Blocked phones are read from the same table by `StoredKnownPhones`.
- `offline_maps` loads the maps that somebody wants to have without internet, see `docs/protocol/map-packages-v1.md`. `MapDownloads` decides what loads and when, and `StoredMaps` is the only place that lets a file become the map that the app shows. What there is to load comes from `public_records`, and `ServerWork` puts the two together.
- `offline_maps` also shows the map. `MapController` holds what is chosen and where the person is, only in memory. `presentation/drawing` turns places into a `MapLook`. The pages get everything that they can do as `MapTools`, so they know neither a plugin nor another feature.
- `placesToShow` in `lib/app` decides which places this person may see. The map itself knows nothing about organisations, accounts, or roles.
- `ServerKeys` in `lib/core/security` says which servers the app believes. `AppServices` makes one of them and gives it to everything that reads an answer.
- `RetryPause` in `lib/core/network` has the pauses after a problem, for all of them.
- `ServerWork` in `lib/app` holds all of them and says when Android has to start the app. `RescueMeshApp` uses it while the app is there, and `workInBackground` in `lib/main.dart` while it is not.
- `PlannedWork.kt` in `packages/rescue_device` is the part for Android. It hands the work to the app when it is there, and otherwise starts a second Flutter engine without a screen. `SharedDeviceStorage` ends that one before it opens the storage.
- `AppServices.upload` is null when the build has no address or no key of a centre. Then nothing of this runs, and `ReportTravel` lets no page speak of the internet.
- `app` turns it on while the app is visible or an SOS is active, the same rule as for the radio. The two know nothing of each other. They meet only in the storage: an answer that the server gave is a message like any other, so the radio carries it back.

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
- `app` puts features together on one page: Help gets the emergency numbers and the band of an active SOS as widgets, and the SOS page gets the numbers, the state of silent mode, and what is proven about the SOS (`IncidentFollower`). The page after a report gets the same. So no feature imports the pages of another one.
- `AppSettings` in `app` keeps the display, the side of the SOS key, and whether this phone looks for others nearby. The menu only shows them and says what was chosen.
- `alerts/domain` decides if an alert may look official and if it is still active. `app` gives the pages the alerts that `public_records` fetched. Development builds add invented examples.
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
