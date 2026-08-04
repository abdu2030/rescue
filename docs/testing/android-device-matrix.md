# Android Device Matrix

RescueMesh targets Android first because mesh and offline field use need broad low-cost device coverage.

## Supported Android Range

- Minimum supported Android version: Android 8.0 Oreo, API 26.
- Primary development target: latest stable Android SDK available in the Flutter toolchain.
- Screen classes: compact phones, large phones, and small tablets.
- Network conditions: online, offline, captive/unstable Wi-Fi, low bandwidth, and intermittent connectivity.

## Reference Devices

| Class | Reference profile | Purpose |
| --- | --- | --- |
| Low-end phone | 2-3 GB RAM, 720p display, Android 8-10 | Validate field accessibility, memory pressure, and offline report creation. |
| Mid-range phone | 4-6 GB RAM, 1080p display, Android 11-13 | Main responder and volunteer acceptance target. |
| Current Android phone | 8 GB RAM or higher, Android 14+ | Validate current OS permissions, notifications, and performance. |
| Small tablet | 7-8 inch display, Android 10+ | Coordinator map and assignment scanning. |
| Emulator baseline | Pixel 5 or equivalent, API 35 when available | Repeatable CI/local smoke testing. |

## Required Smoke Tests

- App launches into the Home tab.
- Report flow can be opened without internet.
- Offline report wording never claims delivery without an acknowledgement.
- Bottom navigation remains reachable on compact screens.
- Text remains readable with large accessibility text settings.
- Exercise environment is visibly separated from production in build metadata and API target.