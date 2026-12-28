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

- App launches into the Help tab. On a phone of 360 x 640 dp, everything on it is visible without scrolling.
- Report flow can be opened without internet.
- From Help, a sign, "I do not know where", and "Save report" save a report. Nothing was typed.
- A draft of an earlier version opens at the review and still has every answer.
- Choose "Left" and "Dark" in the menu and force stop the app. After a start, both are as chosen, and holding the key in the left corner saves an SOS.
- Offline report wording never claims delivery without an acknowledgement.
- Bottom navigation remains reachable on compact screens.
- Text remains readable with large accessibility text settings.
- Exercise environment is visibly separated from production in build metadata and API target.

## Evidence Smoke Tests

These need a real device, because automated tests replace the camera, microphone, and video encoder.

- Take a photo, record a video, record a voice note, and choose one file of each type. Each appears in the list and is still there after a force stop.
- Refuse camera and microphone permission. The app explains it, and the report can still be saved.
- Turn on "Don't keep activities" and take a photo. The photo is recovered when the app returns.
- Send the app to the background while recording a voice note. The part already recorded is kept.
- Choose a video over 60 MB. It is compressed to fit or refused with a reason, and the app stays responsive on the low-end phone.
- Fill the device storage and add a photo. The app reports that storage is full and the report details are unaffected.
- Copy the app's private folder from a debug build. No photo, audio, or report text is readable.

## Storage Smoke Tests

Use a profile build, because signing is much slower in a development build. Switch on airplane mode, and switch Wi-Fi off separately, because some phones keep it on.

- Save an SOS and force stop the app at once. After a start it is still waiting. Repeat this 50 times.
- Type in a report and force stop the app at once. The text comes back.
- Restart the phone with waiting reports and a draft. All of them are still there.
- Set the text size to 200 %. The red field stays visible on Help.
- Hold the red field and the red key for 1.5 seconds, also while walking and with a wet finger. Each saves one SOS. Let go after one second: nothing is saved.
- Tap the red key in the corner on "Safety", in a report that is being written, and with TalkBack. It opens the red field and saves nothing. "Not now" leads back, and the report still has its text.
- With TalkBack, save an SOS on Help with two activations and with one long press.
- With TalkBack, move from the first thing on Help to the next ones. SOS is the first. After saving, the seconds are not said again and again.
- Save an SOS, answer two questions, and force stop the app. After a start, the report page shows both answers.
- Turn on silent mode with loud touch sounds and vibration in the phone settings. No press makes a sound or vibration, and the screen is dark but readable. Turn it off: the brightness is as before.
- Tap each emergency number. The dialler shows it and does not call. Do not press the call button.
- Tap the key twice as fast as you can. There is one SOS or an open red field, never two SOS.
- Open "Is this phone ready?" and use the back gesture. The start screen returns, and the app stays open.

## Phones Nearby Smoke Tests

These need a real device with Google Play services. Use one phone with Android 8 to 11, one with Android 12, and one with Android 13 or newer, because each group asks for other permissions.

- Open "Nearby phones" from "Is this phone ready?". Android asks nothing before "Continue" is pressed.
- Say no. An SOS can still be saved. Say no a second time: the page leads to the app permissions. Allow it there and come back: the page has noticed it.
- Turn Bluetooth off. The page says so, and its button turns Bluetooth on again.
- Press "Test now". The search starts. Repeat it in airplane mode with Bluetooth on.
- Switch off Google Play services in the phone settings. The app starts, saves an SOS, and explains the limit. Switch it on again afterwards.
