# Design System

The rules for how RescueMesh looks and speaks. The idea is a road sign: one glance, one meaning. It should also feel familiar: fire is orange and water is blue, as people know them.

## Colour

Deep blue is the colour of the app: the bar at the top, buttons, and what is chosen. Every other strong colour means something, and never stands alone: a word or an icon says the same. Large black areas and thick black lines are not used, because together with the red of the SOS they feel like an alarm.

| Name | Value | Use |
| --- | --- | --- |
| Deep | `#123A5C` | The bar at the top, buttons, what is chosen |
| Tint | `#E1EAF1` | The ground of a sign without a meaning of its own, and of the keys to call |
| Ink | `#14181B` | Text |
| Paper | `#FFFFFF` | Background by day |
| Field | `#E9ECE8` | Notes |
| Line | `#6F7C84` | Between two parts, and the frame of what can be pressed |
| Quiet | `#4C555B` | Second line of text, "not yet" |
| Red | `#AC0F18` | SOS and danger to life. Nothing else |
| Yellow | `#FFC800` | Warning and hazard |
| Green | `#00633A` | A safe place, or something that is proven |
| Blue | `#004F8F` | Exercise, your own position |
| Night | `#0B0E10` | Background at night. The bar is `#1B2B38` and buttons are `#B9D6EC` then |

### What Happened

Each kind of emergency has one colour, the same on every page. `RescueTone.forIncident` gives it, next to `RescueIcons.forIncident`.

| Kind | Value | Why |
| --- | --- | --- |
| Fire | `#CC4A0A` | Flames. More orange than the red of SOS |
| Flood | `#1767B5` | Water |
| Injury or illness | `#00796B` | First aid. Not a red cross, see below |
| Collapse or landslide | `#7A4E2D` | Earth |
| Violence or threat | `#6D3FA8` | Like no other sign |
| Missing or trapped person | `#A3256B` | Like no other sign |
| Road crash | `#4A5B66` | Asphalt |
| Power or gas | `#FFC800` | The sign for high voltage |
| Something else | Tint | Nothing known yet |

What happened and how far a report came are two things, so they have two signs. The large square one says what happened. A small round mark in front of the words (`SignState`) says how far it came: yellow for a problem, green for a proof. So a yellow square is power or gas, or a message that needs attention, and never the state of a report.

- Text has a contrast of at least 7:1 (NFR-009). `test/design_system/contrast_test.dart` calculates it for the pairs of colours that the app uses. So there is no separate high-contrast mode.
- Quiet text stands only on Paper or Night. On Field it reaches only 6.4:1, so use Ink there.
- A picture on the colour of what happened has at least 4.5:1. The same test checks it, and that no two kinds share a colour.
- `RescueTone` gives a ground and the colour that is readable on it. A tone never colours text.

### On the Map

- The ground of the map is pale (`MapColors`), in colours that people know from other maps: green parks, blue water, yellow main roads. So the signs stand out.
- A sign on the map is the one of the list (`PlaceSign` and `ToneSign`), so people find a row of the list again.

| Sign | Look |
| --- | --- |
| Shelter, hospital, safe point | Green. A shelter that is full or closed has the tint without a meaning |
| Not confirmed lately | A small yellow question mark at the corner |
| Danger area | Yellow, with yellow stripes as far as it reaches |
| Blocked road | Yellow |
| Emergency | The colour and icon of what happened |
| Several places | A round sign with a number. Everything else is square |
| Your own position | A blue point with a white ring, as on other maps |

- A place is never shown without its accuracy and age: "Within about 18 m. 4 min ago (14:14)".
- A green sign next to a position means that it is there, not that it is right. A position that is missing has a yellow sign and one button that helps.
- On the page of an SOS, the position stands below the answers. It is above them only when the person has to do something, so that nothing pushes the questions away.
- Under 30 days the age of the map is a quiet line. After that it is a warning.
- `map_style_test.dart` calculates the contrast of names on every ground, at least 4.5:1. They also have an edge.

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
- Lines are 1 thick, darker between parts than between rows. The frame of a button is 1.5 (`RescueRule`).
- Signs and things that can be pressed have round corners of 10, the SOS field and sheets of 18 (`RescueCorner`). Bands have none.
- What scrolls is inside a `MovingInk`. Flutter draws `Ink` on the next `Material` above it. If that is the page behind the list, lines stay behind when the list is pulled past its end. `RescuePageScaffold` does this, and the walk through all pages checks it.
- No shadows, gradients, or glass.
- `RescueIcons` holds every icon, so one thing has the same icon everywhere. An icon always comes with a word. No red cross on white, because that emblem is protected by law.
- A field has its name above it (`LabelledField`). The name inside the frame cuts off Ethiopic letters.

## The Five Parts

Every screen is made of these. They are in `lib/design_system/components`, know nothing about reports, and get their words from the screen.

| Part | Use | Rules |
| --- | --- | --- |
| `StatusLine` | The blue bar at the top of the start screens. It says how things are, such as "No internet." | The yellow sign appears only for a problem. No internet is not a problem, because the app works without it |
| `RelayLine` | The way of a report from hand to hand | Solid leads to what a signed receipt proves, dashed to what has not happened yet. The words of each step say the same |
| `SosKey`, `SosField`, `SosBand` | The red key in the bottom corner, the large button it grows into, and the band of an SOS that is active | The key is on every screen, in every role, in the same corner. The person chooses the left or the right one in the menu (`KeySide`). Only the SOS page, and what it opens, has none |
| `SignRow` in `SignRows` | Something to choose or to know: a sign, a word, and a few details | The arrow appears only when the row can be pressed |
| `FactStrip` | One to three facts next to each other, such as the short code and the battery level | Words below a fact are labels, never a warning. With large text, the facts stand below each other |

`InfoBand` is for a message that needs a sentence. It has a line above and below. `Choices` are the large answers to one question, `SignKeys` are signs next to each other that begin something, and `SwitchBand` is one switch from edge to edge. `SignGrid` asks for the kind of emergency with one large sign for each. `SideBySide` puts two buttons next to each other, and below each other with large text.

`AlertBand` is the top of an alert. Yellow and the stripes are only for one that is proven to be official. An example has the blue of an exercise. In the list, only a proven alert gets the colour of what happened and a green mark. Every other one stays quiet, so a false alert cannot look as important as a real one. `NumberedSteps` says what to do, before who says so.

There are no cards, coloured labels, chips, or decorative pictures. If something seems to need a box, use a row or a band.

Three rules for what the parts may say:

- `RelayLine` shows a stop as proven only from a receipt that was checked. A stop without a proof is left out when a later one has a proof, because receipts can be lost. `reportPathOf` holds this rule, and its tests check it. The SOS page, the page after a report, and the report page show the same line from the same receipts.
- `StatusLine` counts only phones that this one is connected to. While the app does not look for any, it says nothing about them. It has four lines at most, because with very large text the SOS field needs the room. So the least important part comes last.
- `SosField` promises that an SOS is saved first only while the phone can save one. Otherwise it says that saving may fail, and to call.

### Saving an SOS

Holding the key or the field for 1.5 seconds saves an SOS at once. Two taps do the same, for people who cannot hold:

- A tap on the key opens the field. A tap on that field saves the SOS.
- On Help, the first tap changes the words of the field to "Tap again to save SOS" for 8 seconds. The second tap saves.
- A screen reader has both ways: two activations, or one long press. TalkBack passes the finger on a little late, so the long press takes about 2.5 seconds. A shorter one counts as the first tap, and TalkBack says "Tap again to save SOS".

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

### For People Who Cannot See The Screen

- SOS is the first thing a screen reader reads on Help, Reports, and Safety. From top to bottom it would be the 15th thing on Help. `ReadingPlace` holds the order, and every part next to the SOS needs a place too. In a report that is being written, the title stays first and the key last.
- A message that appears is said by itself: `InfoBand` with `isLive`, and the title of a `SosBand`. Seconds that count and a clock are never part of it, or the screen reader would begin again every second.
- Each message is one thing to hear. Two messages below each other are never read as one.
- Every text has its own place. Text that is no part of a row or a button would belong to the whole page, and be read before everything else. `RescuePageScaffold` takes care of it with `OwnPlaces`, and the walk through all pages checks it (`test/support/loose_words.dart`).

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
