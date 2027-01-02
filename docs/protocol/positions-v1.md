# Where Something Is v1

People help faster when they know where somebody is, and waste time when they trust a place that is old or rough. So every position says how exact it is, since when it is true, and where it comes from (MAP-003, MAP-004). It is the same in an SOS, in a report, and in what members say about an emergency.

The rules are implemented twice: in `lib/core/position/position.dart` and in `backend/src/protocol/position.ts`. Both read `docs/protocol/fixtures/positions.v1.json` in their tests.

## A Position

```json
{
  "latitudeE7": 90123456,
  "longitudeE7": 387612345,
  "accuracyMeters": 18,
  "capturedAt": "2026-08-07T10:00:00.000Z",
  "source": "gps"
}
```

| Field | Values |
| --- | --- |
| `latitudeE7`, `longitudeE7` | Ten millionths of a degree, as whole numbers. That is about a centimetre, and every phone writes the same number |
| `accuracyMeters` | A whole number from 1 to 100,000, see [How Exact](#how-exact) |
| `capturedAt` | When it was measured or chosen. That can be hours before the message |
| `source` | `gps`, `network`, or `pin`, see below |
| `isRounded` | Left out, or `true` when the person wanted to give only the area. Never in a pin |

Nothing may be missing, and nothing may be added. Whoever reads anything else shows no position. The words next to it still count.

| `source` | Meaning |
| --- | --- |
| `gps` | The phone measured it with satellites |
| `network` | The phone estimated it from networks around it, or Android does not say from what |
| `pin` | Somebody chose the point on a map |

**A phone never fills in a position, an accuracy, or a time that it did not measure.** When Android gives no accuracy, the app drops the position.

**Nothing proves a position.** Somebody can change what the phone measures, and can sign any numbers. It counts as much as the words of the same person.

## How Exact

- For a measured position, it is what Android says, rounded up. Android means that the place is within this distance in about two of three cases. So the app writes "Within about 18 m", and never draws it as sure.
- For a pin, it is what a finger covers on the map at that size, and at least 10 m. So a pin on a map of the whole town does not look exact.
- A position that could be more than 100 km away is none.

Every place on the screen shows both: "Within about 18 m. 4 min ago (14:14)". A text that somebody shares names the time and, when it is rough, also the distance.

## Only the Area

Somebody can say where they are without saying the house. The app then replaces the point before it stores, signs, or sends anything.

1. The earth is divided into squares with a side of 57,556 ten millionths of a degree, which is 640 m. For the longitude, the side is divided by the cosine of the middle of this row, because a degree is shorter away from the equator.
2. The point becomes the middle of its square.
3. `accuracyMeters` becomes 453 more, which is the way from the middle to a corner, and at least 500.
4. `isRounded` is `true`.

Everybody in the square gets the same point each time. So ten reports from one house say no more than one. A random point would be different each time, and their middle would show the house.

The time and the source stay. Both say nothing about the house.

- It hides the house, and not the person. In a village, a square can have one house only.
- At the edge of a square, two measurements from the same house can fall on both sides. Whoever reads both learns that the house is near this edge.
- **A rounded position never becomes an exact one.** Who wants to give the exact place later measures again.

## In an SOS and in a Report

`location` of these messages is a position, with the words of the person as `description` when there are some. Without a position, `source` is one of these:

| `source` | Meaning |
| --- | --- |
| `reporterDescription` | There are only words, in `description` |
| `withheld` | The person wants to give no position. `description` can still be there |
| `unknown` | Nobody said anything about the place |

So a helper can tell "does not know" from "does not want to say".

**In an SOS:**

- The choice is made before an emergency, under "What this phone keeps". It is exact unless the person changed it.
- The SOS is stored first. Then the app looks for 0.3 seconds at most for the last position that Android knows, and signs the SOS with it, or without one. It takes the one from which the person can be less far away by now, and none that is older than 24 hours.
- After that the phone measures, for two minutes at most and only while the page is open. A better position follows as `incident.corrected.v1`.
- Each of these is a signed message that other phones carry. So a new one follows only when it is four times more exact, when the one before is older than ten minutes, or at the end when it is twice as exact or somewhere else.
- Android does not ask for a permission above an SOS. The page has a button for it.
- An SOS with the longest position and its signature stays below 1024 bytes.

**In a report,** nothing is measured before the person chose it. Saving never waits for it.

## Two Positions of One Emergency

- **Two say the same when they are not further apart than 100 m,** or than both values of `accuracyMeters` together. Nobody puts a pin on the same metre twice, and that is nothing to decide.
- This can join more than two: when the first fits to the second and the second to the third, all three are together.
- Of those that say the same, every phone shows the most exact one. Of equally exact ones it is the latest, then the most southern, and then the most western.

## On the Phone

- **The app measures only after somebody asked for it,** or after an SOS, and it stops by itself: after one minute, in an SOS after two, and at once when it is exact to 20 m. It also stops when the page closes or the app is not on the screen.
- It has no permission for the time in the background, and no service that measures. `test/app/rescue_device_test.dart` fails when a manifest gets one. MAP-006 allows more only for a role that needs it, with a sign that is always visible. Nothing like that exists yet.
- There is no history. The phone keeps the positions that are in its messages and in an unfinished report, and the choice for an SOS.
- It asks Android itself and not a service of Google. So no company learns from this app where the phone is. Android can still use such a service for the position from networks, as the owner set it up.
- A diagnostic report says only whether the app could find a position.

## Fixture

`positions.v1.json` has positions that are good, positions that both sides refuse, and exact ones with what they become when they are rounded.
