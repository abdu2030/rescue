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
- The page says "Looking for phones nearby". Repeat it in airplane mode with Bluetooth on.
- Turn Bluetooth off and on in the quick settings while the page is open. The page follows both times without a touch.
- On Android 12 or older, turn location off. The page gives a problem number and says that location must be on.
- Close the app without an SOS. The name of the phone in the Bluetooth list of another phone is normal again.
- Save an SOS in an exercise build and turn the screen off. After 10 minutes the search still runs. End the SOS: the notice disappears. Repeat it, and remove the app from the list of open apps: notice and search end.
- Turn the search off and restart the app. It stays off, also during an SOS.
- Switch off Google Play services in the phone settings. The app starts, saves an SOS, and explains the limit. Switch it on again afterwards.

With two phones, 10 m apart, both with the page open:

- Repeat 20 times: close and open the app on one phone. In 19 cases both pages say "1 phone nearby" within 30 seconds (PEER-001). Note the times. Repeat it with an SOS on both and the screens off, and note the result.
- Turn Bluetooth off on one phone. The other one says "Looking for phones nearby" again. Note how long it takes. Turn it on again: they connect without a touch.
- Walk away until the connection ends, and come back.
- With four phones or more, no phone has more than 3 connections. When one leaves, a waiting phone takes its place.
- An exercise build and a production build never find each other.
- Both pages show the same six digits for the same connection. Open the row on both, compare, and press "The same number is there". Close and open one app: the row says "You compared the numbers" without a touch.
- Open the row of the other phone. It says whether the other one has enough battery and free space. With `adb shell dumpsys battery unplug` and `adb shell dumpsys battery set level 7` on one phone, and after a new connection, the other one says "Its battery is almost empty". End it with `adb shell dumpsys battery reset`.
- Press "The number is not there" on one phone. The connection ends, and it does not come back. "Allow it again" brings it back.
- Leave both connected for 16 minutes. The phones part once and connect again by themselves, with another number.
- Save an SOS while both are connected. After its 10 seconds the report page says "1 phone nearby is carrying it", and the other phone says on "Is this phone ready?" that it carries 1 locked report for somebody else. The other phone shows nothing of what the SOS says.
- Answer a question of the SOS, then press "I am safe now". The page says that a phone nearby carries the cancellation.
- Save six reports on one phone within an hour. The sixth says until when it waits, and the other phone carries five. An SOS after that goes over at once.
- Give one phone 1,000 messages of others with a test start file, and connect it to an empty one. While they go over, save an SOS. It starts within 2 seconds (MESH-002).
- With battery level 7 on one phone, see above, a report with "Information only" stays, and an SOS goes over. After `adb shell dumpsys battery reset` and a new connection the report follows.
- Turn Bluetooth off on one phone while a long report is on its way. The report says "Could not be passed on. Trying again." Turn it on again: the report goes over without a touch.

### Results of 2026-12-28

Samsung SM-E135F (Android 14) and incar YQ10S_MAX (Android 13), next to each other on a table, with a USB cable, profile build, Google Play services 26.49.

| Test | Result |
| --- | --- |
| Close and open the app on one phone, 20 times | 20 of 20 connected within 30 seconds. Middle 11 seconds, slowest 28 seconds |
| The app of the other phone is hidden, with an SOS | 3 of 3, slowest 18 seconds |
| The other phone has an SOS, its screen off, and Android in deep idle | 4 of 4, slowest 11 seconds |
| The other phone goes to its home screen | Noticed after about 2 seconds |
| Bluetooth off on the other phone, then on | Noticed within 9 seconds, connected again after 12 seconds without a touch |
| App removed from the list of open apps during an SOS | Search and notice end, the other phone notices it |

- The first version connected in only 1 of 4 tries. It asked phones that had left at their old address, which blocked the radio.
- In an earlier series, 1 of 12 tries failed for an unknown reason, and then 8 in a row because the Bluetooth of the YQ10S_MAX stopped receiving for every app. Turning Bluetooth off and on there helped at once. It also crashed once by itself, and the app recovered. The page now says what to do.
- Not tested: 10 m distance, both screens off with an SOS on both, three phones or more, a battery without a cable, Android 8 to 12.

### Results of 2026-12-28: Proving and Comparing

The same two devices and the same setup, with the session of `docs/protocol/peer-session-v1.md`.

| Test | Result |
| --- | --- |
| Both open the app | Connected, and both proved their device |
| The proof, on a 32-bit phone | About 1 second, of 10 allowed |
| The number on both pages | The same six digits in 3 of 3 connections, and new ones each time |
| "The same number is there" on both, then one app is closed and opened | Connected after 19 seconds. Both say "You compared the numbers" without a touch |
| "The number is not there" on one | The connection ends at once. The next attempt is turned away, and that page says why. The other phone goes on looking |
| "Allow it again" | Connected after 27 seconds |
| Update from the version before, with a waiting report | The report is still there |
| Both stay connected for 16 minutes | Each phone changed its name and its radio address exactly 15 minutes after its start. Connected again after 25 and 13 seconds without a touch, and recognised under the new name |

- Not tested: a phone that really sits in the middle, a changed name with the screen off, three phones or more, and an app with another version of the session. The tests of the code cover the last one.

### Results of 2026-12-28: What the Phones Can Do

The same two devices and the same setup.

| Test | Result |
| --- | --- |
| Both open the app | Connected, the same number on both. Each page says that the other phone has enough battery and free space |
| Proof and capabilities together | About 1.3 seconds from the connection, of 10 allowed |
| One phone pretends to have 7 % battery without a cable, and connects again | The other one says "Its battery is almost empty" in the list, and "Almost none" on the page of that phone |

- Not tested with devices: a phone with little space, and two phones without a common message version. The tests of the code cover both.

### Results of 2026-12-28: Which Messages Are Missing

The same two devices. The app itself has nothing to offer yet, so a separate start file gave each phone 3000 made-up messages, in memory only. The normal app was installed again afterwards.

| Test | Result |
| --- | --- |
| Both phones have the same 3000 messages | One offer of 74 bytes from each phone, and nothing more |
| A new SOS on one phone while both are connected | Asked for 0.8 to 1.1 seconds after it was there |
| One phone lacks 2 of 3002 messages when they connect | It asked for exactly these 2, about 1 second after the offers and 2 seconds after the start of the proof. Each phone said about 1.4 KB |
| The same with the whole list, before `parts` existed | 16 seconds, and more than 33 KB from each phone |
| The messages in the real storage of each phone | Read on both, and none may leave |

- The radio carried about 2 KB in a second in each direction while both phones talked. Plan the size of messages and photos with that.
- Not tested with devices: three phones at once, and two phones that have completely different messages.

### Results of 2026-12-30: Passing Reports On

The same two devices. A separate start file gave the app its own storage, so real reports stayed untouched. The normal app was installed again afterwards. Reports were locked with the test key.

| Test | Result |
| --- | --- |
| Save an SOS while both are connected | It waits its 10 seconds, then it leaves. The signed receipt is back 1.1 seconds later. "1 phone nearby is carrying it" appears |
| Size of an SOS on the radio | 717 to 720 bytes. Locking and packing takes 0.08 seconds, checking and storing 0.11 seconds |
| Open the message that travelled with the secret half of the test key | It opens, and hash and signature are right |
| Answer a question of the SOS, and end it | Each goes over as its own message in less than half a second |
| The largest report: 2,000 Amharic letters and 10 photo entries | 9 KB, 5 seconds until the receipt |
| Carry the SOS of a third phone, which was made up | It goes over with 2 hops, and the receipt is kept for its writer |
| A message that was changed on the way | Refused as `notValid`. The writer reads "Could not be passed on. Trying again." The connection stays |
| A message of a device that was withdrawn | Refused as `revoked`. The connection stays. Since Week 5 Day 5 it is carried like that of every guest |
| Turn Bluetooth off while the largest report is on its way | Noted as failed as soon as the connection ends. The report goes over by itself, 22 seconds after Bluetooth is on again |

- Found and fixed: an SOS gave the radio more power at once, which ended the connection for about 15 seconds. Now the SOS and its end go to the connected phones first, and the radio changes 20 seconds later.
- Found and fixed: a phone that says nothing gave up its place after 10 seconds. The largest report needs half of that, so it is 20 seconds now.
- Not tested with devices: three real phones, 10 m distance, a phone that is full, and messages with the screen off.

### Results of 2026-12-30: Lost Radio, Missing Permission, False Messages

The same two devices, next to each other, with a separate start file and its own storage. The refused messages and the 20 rounds are in `docs/reviews/week-3-mesh-review.md`.

| Test | Result |
| --- | --- |
| The permission to find phones is missing | The page asks for it, and an SOS is saved all the same |
| Say no twice | The page says that Android does not ask again, and leads to the app permissions |
| Allow it there, with a waiting SOS | The SOS went over by itself 18 seconds after coming back |
| Turn Bluetooth off on the sending device during the largest report | Noted after 0.7 seconds. It went over 18 seconds after Bluetooth was back |
| Turn Bluetooth off on the receiving device during the largest report | Noted after 11 seconds. It went over 28 seconds after Bluetooth was back |
| The largest report with Wi-Fi off, several times | 0.7 to 2.8 seconds |

- With Wi-Fi on, both devices also used the shared network, and the largest report needed 0.5 seconds. Turn Wi-Fi off for these tests, because a disaster has no router.
- Still to do, with two healthy phones: 20 rounds each indoors, outdoors, and among many people, 10 m apart, with the screens on. The phone notes when it found the other one, when both had proved their device, and when the signed receipt was back. 57 of 60 must arrive, and 19 of 20 must be found within 30 seconds at each place.
- Still to do, with four phones: three of them carry the same SOS, and the fourth one meets all three. It must show one more carried report, and "Messages that came more than once" in the diagnostic report must go up by one.
- Still to do, with two phones: a report with a photo, and one with a video of 20 MB. Turn Bluetooth off and on five times during the video, and close the app once. Afterwards "Files carried for others" must be 2, and both files on the page of the report must have a phone that carries them. Write an SOS on each phone during the video, and note how long its receipt takes. Take the charger away below 20 % battery: the video must stop, and an SOS must still go over.
- Still to do, with one phone and a computer in the same Wi-Fi: start the server with the test key, and a development build with its address. Write a report without internet, then turn Wi-Fi on. The page of the report must show "Coordination centre" as reached within a minute. Do the same with an SOS and the screen off. Then stop the server: "Is this phone ready?" must say that it does not answer, and the next report must arrive after it is back.
- Still to do, with the same phone and computer: sending with the app closed (SYNC-001). Write a report without internet, remove the app from the list of open apps, and turn Wi-Fi on. The server must have the report within a minute, 10 times out of 10. Do the same after a restart of the phone without opening the app, with an SOS, with "I can help" of a member, in battery saver, and after the phone lay still for an hour with its screen off. Note how long each takes. Then open the app in the moment in which it sends: it must show its reports within 3 seconds.
- Note also how fast the video goes, how warm the phones get, and how much battery an hour of it needs. The plan calculates with 2 KB in a second.

### Still to Do: Three Phones and the Server

The gate of Week 4. The first phone writes, the second one carries, and the third one has internet. The first and the third must never meet, so put them in places from which neither finds the other, and walk with the second one. Turn Wi-Fi and mobile data off on the first two.

Start the server on a computer with the test key, see `docs/environments.md`. The third phone reaches it over its cable with `adb reverse tcp:3000 tcp:3000` and a development build with `RESCUEMESH_API_BASE_URL=http://127.0.0.1:3000`.

| Step | What must happen |
| --- | --- |
| 1. Write an SOS on the first phone, next to the second one | After its 10 seconds: "1 phone nearby is carrying it" |
| 2. Walk to the third phone | The server has the SOS once. Nothing changes on the first phone |
| 3. Walk back | The page of the SOS shows "Coordination centre" as reached. An open page changes by itself |
| 4. Write another SOS next to the second phone, and end it. Then walk to the third one | It gets the cancellation and not the SOS. "Cancelled reports of others" is 1 on both phones |
| 5. Write a report with a photo and a video of 20 MB. Walk away and come back five times, once for only a minute, and close the app of the second phone once | The video goes on where it was, also in the middle of a piece |
| 6. Write an SOS on each phone during the video | It is on the next phone within 3 seconds after its 10 seconds |
| 7. Walk to the third phone until both files are there, then back | "2 phones nearby" for the report, the photo, and the video |
| 8. Stop the server, bring a report to the third phone, and start the server again | "Is this phone ready?" says that it does not answer. The report arrives later by itself |
| 9. Turn the screens off with an open SOS, and repeat steps 1 to 3 | The same, perhaps later. Note how long each step takes |

The tests of the code cover all steps except the last one, see `docs/reviews/week-4-gateway-review.md`.

### Still to Do: Maps

One phone and a computer, as for the upload. Publish a file of at least 50 MB as in "Publishing a Map" of `docs/protocol/map-packages-v1.md`. For the second table it has to be a real map, see `docs/environments.md`.

| Step | What must happen |
| --- | --- |
| 1. Save the map over Wi-Fi, and turn Wi-Fi off in the middle | The page waits for internet. What came before stays |
| 2. Turn on mobile data | Nothing loads. "Use mobile data" asks first, and names only what is missing |
| 3. Turn on Wi-Fi | It goes on from the same number of MB |
| 4. Remove the app from the list of open apps in the middle, and open it again | The same, with at most 4 MB more to load |
| 5. Open another app while it loads | It goes on for some time. Note how long, and after how many minutes Android stops it |
| 6. Publish a newer version | It comes by itself while the app is open, and the map before stays until the new one is checked |

- Note how long the check of the whole file takes on the slowest phone, and whether the page stays smooth meanwhile.

Then the map itself, in airplane mode:

| Step | What must happen |
| --- | --- |
| 1. Open "Map" | Roads, water, and names in Latin and Amharic letters are there within 2 seconds |
| 2. Move, turn, and make it larger and smaller with two fingers | It follows the fingers. Names and signs do not jump |
| 3. Press a shelter, a group of signs, and an empty place | The shelter, a closer look, and the distance to the place |
| 4. Mark where you are, and open the nearest safe place | The arrow points there. Turn around with the phone: it still points there |
| 5. Hold the phone next to something of iron | The page says that the compass is not exact |
| 6. Share a place as an SMS, and press the link on the other phone | This app is in the list of map apps, and shows the same place. Do it also while a report is open there: the place is above it, and going back leads to the report |
| 7. Change to another page and back 20 times | The map is where it was, and the memory of the app does not grow |
| 8. Turn on TalkBack | Everything on the map can also be reached in the list of all places |
| 9. Look at it at night, and with the largest letters | Names can be read |
| 10. The same on a 32-bit phone with 3 GB memory | The same. Note the time of step 1 |
| 11. Look at the permissions of the app in the settings of Android | Location is "only while using the app" or off. There is no "all the time" |

### Still to Do: The Position

Do it outside, in a house, and on a phone with Android 11 or older too. The app must not show a place that is wrong by more than it says.

| Step | What must happen |
| --- | --- |
| 1. Save an SOS before the app ever asked for the location | It is saved at once, and no question of Android covers it. "Allow it" asks |
| 2. Choose "Approximate" in the question of Android 12 or newer | The page says that the position is only rough, and how to change it |
| 3. Refuse twice | The button opens the settings of the app. Allow it there and go back: the phone measures by itself |
| 4. Turn location off for the whole phone, and save an SOS | The same, with the settings for location |
| 5. Save an SOS in airplane mode, outside | Satellites find the place. Note the seconds until 100 m and until 20 m |
| 6. The same in a house, without Wi-Fi | After two minutes the page says that nothing was found, and the SOS stays active |
| 7. Close the app while it measures, and lock the screen while it measures | The sign of Android for location goes away within a few seconds |
| 8. Choose "about 500 m" in a report, three times from the same place | The same point each time, and it is not the house. At the edge of a square there can be two points |
| 9. "Find my position" on the map with a cross, and hold the map while it moves | The point below the cross is the one that counts |
| 10. Compare the point with another map app | It is within the distance that the app says |
| 11. Look at the battery after ten searches | Nothing that somebody notices |
