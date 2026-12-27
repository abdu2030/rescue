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

Text follows the size that the person chose on the phone, up to 200 %. Headings and the words in the SOS field stop at 150 %, because they are large already and would break. The letters "SOS" in the field keep their size.

## Space, Lines, Corners, Icons

- Distances are steps of 4 (`RescueSpace`). The edge of the screen is 16.
- Lines are 2 thick between parts and 1 between rows (`RescueRule`).
- Things that can be pressed have corners of 4. Bands have none.
- No shadows, gradients, or glass.
- `RescueIcons` holds every icon, so one thing has the same icon everywhere. An icon always comes with a word. No red cross on white, because that emblem is protected by law.
- A field has its name above it (`LabelledField`). The name inside the frame cuts off Ethiopic letters.

## The Five Parts

Every screen is made of these. They are in `lib/design_system/components`, know nothing about reports, and get their words from the screen.

| Part | Use | Rules |
| --- | --- | --- |
| `StatusLine` | The dark line at the top of the start screens. It says how things are, such as "No internet." | The yellow sign appears only for a problem. No internet is not a problem, because the app works without it |
| `RelayLine` | The way of a report from hand to hand | Solid leads to what a signed receipt proves, dashed to what has not happened yet. The words of each step say the same |
| `SosKey`, `SosField`, `SosBand` | The red key in the bottom corner, the large field it grows into, and the band of an SOS that is active | The key is on every screen, in every role, in the same corner. The person chooses the left or the right one in the menu (`KeySide`). Only the SOS page, and what it opens, has none |
| `SignRow` in `SignRows` | Something to choose or to know: a sign, a word, and a few details | The arrow appears only when the row can be pressed |
| `FactStrip` | One to three facts next to each other, such as the short code and the battery level | Words below a fact are labels, never a warning. With large text, the facts stand below each other |

`InfoBand` is for a message that needs a sentence. It has a thick line above and below. `Choices` are the large answers to one question, `SignKeys` are signs next to each other that begin something, and `SwitchBand` is one switch from edge to edge. `SignGrid` asks for the kind of emergency with one large sign for each. `SideBySide` puts two buttons next to each other, and below each other with large text.

`AlertBand` is the top of an alert. Yellow and the stripes are only for one that is proven to be official. An example has the blue of an exercise. `NumberedSteps` says what to do, before who says so.

There are no cards, coloured labels, chips, or decorative pictures. If something seems to need a box, use a row or a band.

Three rules for what the parts may say:

- `RelayLine` shows a stop as proven only from a receipt that was checked. A stop without a proof is left out when a later one has a proof, because receipts can be lost. `reportPathOf` holds this rule, and its tests check it.
- `StatusLine` says nothing about phones nearby while the app cannot find them.
- `SosField` promises that an SOS is saved first only while the phone can save one. Otherwise it says that saving may fail, and to call.

### Saving an SOS

Holding the key or the field for 1.5 seconds saves an SOS at once. Two taps do the same, for people who cannot hold:

- A tap on the key opens the field. A tap on that field saves the SOS.
- On Help, the first tap changes the words of the field to "Tap again to save SOS" for 8 seconds. The second tap saves.
- A screen reader has both ways: two activations, or one long press.

The rules behind it, each with a test:

- A white line in a dark frame grows while somebody holds, and the red gets darker. The frame keeps the line visible above a white page, and a paler red would look switched off. The thumb covers the key, so its line and words are above it. On a phone without animations the line grows in three steps, and the time stays 1.5 seconds.
- The finger may tremble, as long as it stays on the red. Letting go late, more taps, and a second finger never save a second SOS.
- The key and the field make no sound and no vibration, because the person may be hiding.
- What appears under the finger ignores touches for its first half second (`TouchPause`). Otherwise the last of several quick taps would answer the first question, or press "Not now".
- "Cancel SOS" stays in view while the questions move, because there are only 10 seconds for it. With large text or an open keyboard it moves too, because nothing else would fit.

### Questions

- A screen asks one question. The answers are large, and one tap answers and goes on.
- Only the kind of emergency and the place are asked before the review. "I do not know where" is an answer too. Everything else is offered on the review, and nothing there stops the person from saving.
- An answer that nobody gave is never shown as chosen, and "I do not know" takes an answer back.
- Going back leads to the step before. "Finish later" leaves, and the report stays.

Pages open above the bar at the bottom, so the key stays where it is. A task that covers the bar, such as a new report, has the key in its own `ActionBar`.

### Silent Mode

One switch on the SOS page turns off the sounds and vibration of the app, switches to the dark colours, and makes the screen dark. No red ground is on the SOS page then. The switch stays in view on the start screens while it is on.

It covers this app only. Calls, alarms, other apps, and a screen reader can still make a sound, and the switch says so. It ends when the app is closed, because a phone that stays dark looks broken.

## Texts And Languages

All texts are in `lib/l10n/app_en.arb`. Each one has a description for translators. `"x-safety": true` marks texts that a person may act on in danger.

To change a text, edit the file and run `flutter gen-l10n`. In a widget, use `context.texts`.

A time says how long ago first, then the time: "12 min ago (14:18)". Use `timeText`, inside an `AgeBuilder`, which keeps it true while the page is open. A time in the future, from a phone with a wrong clock, gets no age.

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

Each screen must also hold the longer texts at 200 %. That is checked without a picture, because long words break at that size.

There is no Amharic translation yet. The `amharic` pictures use letters **without meaning**. They prove that the font and the layout hold, and nothing about the words.

The tests fail when a text is cut off, or when a screen looks different from its stored picture. The difference is saved in `test/pictures/failures`. When a change is wanted, look at the new pictures and store them:

```bash
flutter test test/pictures --update-goldens
```

The comparison ignores how Windows and Linux draw the edges of letters. On each part as high as a phone, it allows 4 different squares of 4 x 4 pixels. Another icon makes at least 7 different in one place.
