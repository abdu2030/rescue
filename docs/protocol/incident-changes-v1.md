# Several People, One Emergency v1

Members who work on the same emergency say what they know about it, also without internet. Two of them can say different things at the same time. Nothing of that may get lost, and nobody may have to guess which one counts (SYNC-004).

This is one more kind of command of `synchronisation-v1.md`. Everything there is true here too, for example that each command counts once.

**It is not the report of a guest.** That one is locked for the coordination centre, and only the phone that wrote it can correct it, see "Corrections and Cancellations" in `message-envelope-v1.md`. A change by a member names the same `incidentId`, so a person at the centre can see both, but the server and the phones do not put them together.

The rules for the content are implemented twice: in `backend/src/protocol/incident-change.ts` and in `lib/features/shared_incidents/domain/incident_change.dart`. Putting the changes together happens only on the phones, in `incident_picture.dart` next to it. Both read `docs/protocol/fixtures/incident-changes.v1.json` in their tests.

## The Idea

- **A change** is a signed message of its own. Nobody changes or deletes it later, also not the server.
- **What is known** is calculated from all changes, on each phone by itself. It is stored nowhere, so it can never differ from them.
- **The order does not matter, and no clock does.** Each answer says which other answers its writer had seen. So every phone that has the same changes shows the same. The times are only there for people to read.

## A Change: `incident.changed.v1`

```json
{
  "accountId": "acc_abeba",
  "incidentId": "inc_<32 hexadecimal digits>",
  "changes": {
    "peopleAffected": { "value": 5, "seen": ["msg_<32 hexadecimal digits>"] },
    "urgency": { "value": "high", "seen": [] }
  },
  "note": "The bridge is closed.",
  "isDecision": true
}
```

- `changes` has one answer for each question that the person answered, and can be empty when there is a `note`.
- `seen` names the changes whose answer to this question counted for the writer at that moment, by their `messageId`, 20 at most. It is empty for the first answer.
- `note` can be left out. It has up to 1000 signs, and line breaks are allowed.
- `isDecision` is left out, or `true` for a [decision](#decisions). Then `changes` is not empty.
- A change that says nothing, or has an unknown field, is `notValid`.

| Question | `value` |
| --- | --- |
| `incidentType` | As in a report, see `message-envelope-v1.md` |
| `urgency` | `lifeThreatening`, `high`, `soon`, or `information` |
| `peopleAffected` | A whole number from 0 to 999 |
| `hasInjuredOrTrapped`, `hasAccessibilityNeeds`, `hasImmediateHazard` | `true` or `false` |
| `place` | One line with up to 200 signs, in the words of the person |
| `position` | A pin on the map, see [Where It Is](#where-it-is) |

Words have no hidden signs, such as those that turn the direction of writing. The app takes them out before it signs.

## Putting Them Together

For each question by itself:

1. An answer **replaces** the answers that its writer had seen.
2. When these say different things, it replaces only those of the same person. The others stay. A [decision](#decisions) replaces them all.
3. What nobody replaced **counts**. If all say the same, that is known. If they say different things, the question is **open**.
4. An answer is gone only when one that counts replaced it, directly or step by step. So answers that replace each other in a circle hide nothing: all of them count. That happens only when somebody does it on purpose.

An answer that names a change that is not here ignores that name.

| What happens | What comes out |
| --- | --- |
| Two people answer different questions | Both count |
| Two people write a note | Both stay |
| Abeba says 3. Dawit sees it and says 5 | 5 |
| Both say 5 without knowing of each other | 5, from two people |
| Abeba says 3 and Dawit says 5, without knowing of each other | Open, 3 and 5 side by side |
| Then Sara sees both and says 5 | Still open. 5 has two people now |
| Then Abeba sees both and says 5 | 5. She took back her own answer, and nobody says 3 any more |
| A coordinator sees 3 and 5 and decides for 5 | 5 |
| Later an answer 7 arrives from a phone that only knew the 3 | Open, 5 and 7. The coordinator had not seen the 7 |

**What is merged without a person** is everything that can be true together, and whatever somebody corrected knowingly. **What a coordinator decides** is every question with two different answers. There is no question for which the phone may choose by itself: each of them decides where help goes, how much, or how fast.

While a question is open, the app shows all answers with their writers and times. It never shows only one of them, and never says which one is newer as if that were better.

### Where It Is

```json
{
  "latitudeE7": 90105000,
  "longitudeE7": 387613000,
  "accuracyMeters": 44,
  "source": "pin"
}
```

- `pin` is the only `source` in this version: somebody chose the point on a map. A phone that measures its position comes later.
- `accuracyMeters` is a whole number from 1 to 100,000. The app takes what a finger covers on the map at that size, and at least 10. So a pin on a map of the whole town does not look exact.
- **Two pins say the same when they are not further apart than 100 m,** or than both values of `accuracyMeters` together. Nobody puts a pin on the same metre twice, and that is nothing to decide.
- This can join more than two: when the first pin fits to the second and the second to the third, all three are together.
- Of pins that say the same, every phone shows the most exact one. Of equally exact ones it is the most southern, and then the most western.
- While the question is open, the map shows every pin, each with a hint that members disagree.
- `place` and `position` are two questions. The words "behind the school" are still right when somebody moves the pin.

### Decisions

- Only a coordinator or an administrator can write one. The server asks for the role at that moment, and refuses it otherwise.
- It is a change like all others. The answers that it replaced stay readable under "Everything that was said".
- It ends only what the coordinator had seen.
- Two coordinators can decide differently without knowing of each other. Then the question is open again.

A member who sees two different answers can still give an own one. It stands beside the others and decides nothing.

## Who May Say and Read It

| Who | May write | May read |
| --- | --- | --- |
| Coordinators and administrators | About every emergency in their areas | All changes in their areas |
| Everybody else | While they have an open assignment that names this `incidentId` | All changes about it, for as long |

- **What was written in time counts.** When the assignment ends, a change that was written before that is still accepted when it arrives later. So nobody loses what they saw without internet.
- When the assignment ends, the phone deletes what others said about it. What somebody wrote, they can still fetch.
- **An emergency belongs to one area for ever,** or to the whole organisation. The first assignment or change that names it decides that. A coordinator with areas can neither write about one in another area nor give somebody an assignment for it.
- A change belongs to the area of its emergency, whoever wrote it. So a decision of somebody who leads the whole organisation reaches exactly those who need it.
- **An assignment stays with its emergency.** A later change of the same assignment names the same `incidentId`, also the one that ends it. Otherwise the server says `notValid`. It may begin without an emergency and get one later.
- Who leaves the organisation and comes back needs a new assignment.
- Two organisations never see what the other one says, also about the same `incidentId`.

## On the Server

- The subject is `incident/<incident id>/<message id>`, and `/<region id>` for an area. Each change has its own, so none takes the place of another.
- A second change with the same number from another phone is refused, because `seen` must name exactly one.
- When somebody gets or loses an assignment for an emergency, they may see something else. So the cursor does not fit any more, and the phone starts again, see "Starting Again" in `synchronisation-v1.md`.
- The server does not put changes together and does not know which questions are open.
- **The changes are readable for the server** (decided on 2027-01-02). `https` protects them on the way, and whoever runs the server can read them. This counts only for practice. It must be decided again before real use, see `docs/security/initial-threat-model.md`.

## On the Phone

- A change is stored and signed first, and counts on this phone at once. It is marked until the server confirmed it.
- The phone believes the server about who wrote a change. It checks that the message fits to what the server says, and that its content is good. It does not check the signature of each writer again: without the server, a key says nothing about a person. The signed message stays, so that can be done later.
- A change that the server refused, or that arrived too late, does not count. The app shows it with the reason, so that the person can say it again.
- Like an assignment, an emergency is shown only while the [authorisation](accounts-and-devices-v1.md) allows it.
- The map shows an emergency with a `position` to those who may read it, and only while the account is unlocked. It says how many people were sent there, as far as this person may know, and never where they are now.
- The app does not hand the position of an emergency to other apps.
- People have no names yet. The app shows "You", or "Member" with three signs that are calculated from the account id like a report code. They are the same on every phone.

## Fixture

`incident-changes.v1.json` has contents that are good, contents that both sides refuse, and cases with changes and what must come out. The app puts the changes of each case together in every order.

## Known Limits

- Nothing ends an emergency yet. So the phones of coordinators keep every change, and the server too. States such as "on scene" and "resolved" come with the page for tasks.
- The report of a guest and what members say about it are not put together, because the server cannot read the report.
- A member who uses a changed app can leave out of `seen` what they saw, and so replace an answer bit by bit. The earlier answers stay readable with their writers, so it can be noticed.
- A coordinator sees an emergency on the phone only when somebody said something about it, or when they have an assignment for it. An assignment for somebody else does not show it yet.
- More than 20 different answers to one question need more than one decision.
- The phone reads all changes again each time. 1000 of them need 0.1 seconds on a computer. Nobody has measured it on a phone yet.
- Nobody gets a message that something must be decided. Coordinators see it when they open the page.
