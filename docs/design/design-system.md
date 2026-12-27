# Design System

The rules for how RescueMesh looks and speaks. The idea is a road sign: one glance, one meaning.

## Colour

A calm screen is black and white. A colour always means something, and never stands alone: a word or an icon says the same.

| Name | Value | Use |
| --- | --- | --- |
| Ink | `#14181B` | Text, lines, buttons |
| Paper | `#FFFFFF` | Background by day |
| Field | `#E9ECE8` | Maps and notes |
| Quiet | `#4C555B` | Second line of text, "not yet" |
| Red | `#AC0F18` | SOS and danger to life. Nothing else |
| Yellow | `#FFC800` | Warning and hazard |
| Green | `#00633A` | A safe place, or something that is proven |
| Blue | `#004F8F` | Exercise, your own position |
| Night | `#0B0E10` | Background at night |

- Text has a contrast of at least 7:1 (NFR-009). `test/design_system/contrast_test.dart` calculates it for the pairs of colours that the app uses. So there is no separate high-contrast mode.
- Quiet text stands only on Paper or Night. On Field it reaches only 6.4:1, so use Ink there.
- `RescueTone` gives a ground and the colour that is readable on it. A tone never colours text.

## Type

Barlow, with Noto Sans Ethiopic for Amharic and Tigrinya. Both are in `assets/fonts` under the SIL Open Font License. The licence texts are bundled and registered with `LicenseRegistry`, but no screen opens the licence page yet.

| Style | Size | Use |
| --- | --- | --- |
| `display` | 44 to 70, bold | SOS, the title of an alert, a key figure |
| `headline` | 24 to 34, bold | The one question of a screen |
| `title` | 16 to 20, bold | Names, choices, steps |
| `body` | 16 | Everything else |
| `small` | 14 | Labels only, never a warning |

Text follows the size that the person chose on the phone, up to 200 %. Headings and the SOS button stop at 150 %, because they are large already and their words would break.

## Space, Lines, Corners, Icons

- Distances are steps of 4 (`RescueSpace`). The edge of the screen is 16.
- Lines are 2 thick between parts and 1 between rows (`RescueRule`).
- Things that can be pressed have corners of 4. Bands have none.
- No shadows, gradients, or glass.
- `RescueIcons` holds every icon, so one thing has the same icon everywhere. An icon always comes with a word. No red cross on white, because that emblem is protected by law.
- A field has its name above it (`LabelledField`). The name inside the frame cuts off Ethiopic letters.

## Texts And Languages

All texts are in `lib/l10n/app_en.arb`. Each one has a description for translators. `"x-safety": true` marks texts that a person may act on in danger.

To change a text, edit the file and run `flutter gen-l10n`. In a widget, use `context.texts`.

To add a language:

1. Copy `app_en.arb` to `app_<code>.arb` and have a person translate it.
2. A native speaker approves each text. Their name goes into `x-approvedBy` in the `@` entry of that text. This repository is public, so ask first whether they agree to be named, or use initials.
3. Run `flutter gen-l10n` and store pictures in that language.

Machine translation is never used for safety texts (LANG-001). `test/l10n/language_files_test.dart` fails when a language is incomplete or a text has no approver. The test cannot tell whether a person really read it.

Two things stay in English on purpose: the diagnostic report, which is for support, and the example pages, which exist only in development. Each example page gets real texts together with its feature. `tool/check_architecture.dart` lists them.

## Pictures

`test/pictures` takes a picture of each critical screen in four styles:

| Style | Shows |
| --- | --- |
| `light` | The normal state |
| `night` | Dark mode |
| `large` | 200 % text |
| `amharic` | Ethiopic letters, 40 % longer than English (LANG-004) |

There is no Amharic translation yet. The `amharic` pictures use letters **without meaning**. They prove that the font and the layout hold, and nothing about the words.

The tests fail when a text is cut off, or when a screen looks different from its stored picture. The difference is saved in `test/pictures/failures`. When a change is wanted, look at the new pictures and store them:

```bash
flutter test test/pictures --update-goldens
```

The comparison ignores how Windows and Linux draw the edges of letters. It allows 4 different squares of 4 x 4 pixels. Another icon makes at least 7 different.
