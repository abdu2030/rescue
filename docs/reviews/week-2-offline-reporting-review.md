# Week 2 Offline Reporting Review

Date: 2026-12-27
Scope: Week 2 Day 7. Offline reporting under airplane mode, process kill, restart, reboot, partial writes, and damaged data.

## Gate

| Requirement | Result | Evidence |
| --- | --- | --- |
| Offline reporting survives a reboot | Met | On the phone, in airplane mode with Wi-Fi off. The storage files were identical before and after the reboot, all 12 reports were still waiting, and the unfinished report still had its text. |
| Reports stay encrypted | Met | No test phrase from a report was found in the app folder on the phone. The database file has no SQLite header. |
| Reports enter the signed outbox | Met | `incident_outbox_test.dart`, `storage_failure_test.dart` |
| Guest mode exposes no protected data | Met | `guest_screens_test.dart` opens every page a guest can reach, with the production configuration. |

## Problems Found and Fixed

1. A damaged database or a damaged key stopped the app from saving any new SOS. The app now puts the damaged storage aside, copies every readable report into new storage, and says that older reports may be missing. See "Damaged Storage" in `docs/persistence/local-schema.md`.
2. Guests in a production build could open protected sample pages, load an invented authorisation, and see an invented weather alert. Examples now exist only in development.
3. An SOS was stored only after it was signed. On the reference phone the development build needs about 2.5 seconds for that, and an SOS was lost when the app was killed up to 3 seconds after the tap. It is now stored first and signed afterwards. If the app is closed in between, the next start finishes the job.
4. The role sheet and two selection fields did not fit on a small screen or with large text.
5. "Save SOS now" scrolled out of view. It now stays at the bottom, in reach of the thumb.

## Automated Tests

- Process kill: 50 copies of the storage are taken before, during, and after signing. After reopening, each copy contains every stored SOS exactly once.
- Partial write: the write-ahead log is cut at 24 places. Earlier reports stay complete.
- Damaged data: each page of the database is damaged in turn. An SOS can be saved afterwards in every case.
- Guests: 12 pages at 360 x 640 with normal and 200 % text. The test also checks touch targets, labels, and a contrast of 4.5:1.
- One hand: the SOS button is in the lower half of the screen at 100 %, 130 %, and 200 % text.

Results on 2026-12-27: `flutter test` 267 passed, `flutter analyze` no issues, architecture check passed, formatting unchanged. The tests run 91.7 % of the lines of the reporting flow (`lib/app`, storage, protocol, security, reporting, tracking, diagnostics). The camera, microphone, and video code is mostly not covered, because it needs a real device. See the evidence tests in `docs/testing/android-device-matrix.md`.

## Phone Tests

Low-end reference phone, Android 14, 32-bit, in airplane mode with Wi-Fi off.

| Test | Build | Result |
| --- | --- | --- |
| Save a full report offline, then force stop | Development | Still there and waiting |
| Type a draft, then force stop at once | Development | Text came back |
| Reboot with 12 waiting reports and a draft | Development | All there |
| Tap SOS and kill the app at once, 50 times | Profile | 50 of 50 kept |
| Tap SOS and kill the app at once, 3 times | Development | 0 of 3 kept |
| Tap SOS and kill the app after 1 second, 2 times | Development | 2 of 2 kept |
| 200 % text on the home screen | Profile | SOS button and tabs stay visible |

The three losses are expected with the development build. Its first write reaches the disk about 0.3 seconds after the tap, and nothing can be recovered before that. In the profile build this takes less than 0.1 seconds. The screen says "Saving your SOS" during that time and never that it is saved. The profile build was not measured without the fix, so the 50 tries do not show how much the fix improved it.

## Known Limits

- Nothing leaves the phone before the mesh transport of Week 3. The app says so.
- Damage that happens while the app is open is repaired only at the next start.
- An SOS that is tapped while the storage is still opening is safe only once it is open.
- The report form starts with "Life-threatening", 2 people affected, "injured or trapped", and "hazard nearby" already chosen. A coordinator cannot tell these from real answers. Decide this in the redesign.
- A basic report needs 5 taps. INC-002 and NFR-008 ask for 4. This belongs to the redesign.
- Contrast was tested at 4.5:1. NFR-009 asks for 7:1. This belongs to the redesign.
- TalkBack and switch access were not tried by hand.
- An SOS contains no measured place yet.
- The app lock does not cover "My reports".
- The reboot test ran once, on one phone.
