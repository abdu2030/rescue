# Week 3 Mesh Review

Date: 2026-12-30
Scope: Week 3 Day 7. Finding phones nearby, proving a device, passing a signed report on, and refusing what is false. The test at three places is still open.

## Gate

| Requirement | Result | Evidence |
| --- | --- | --- |
| Two supported devices find each other | Met on a table | 20 of 20 within 14 seconds |
| They exchange a valid compact report securely | Met on a table | 20 of 20 arrived over an encrypted connection, each with a signed receipt |
| Changed, withdrawn, unsupported, and unauthorised traffic is refused and noted | Met | Every case below was sent over the real radio. The phone counted each reason |
| Found within 30 seconds in 19 of 20 tries, 10 m apart, at 3 places (PEER-001) | **Open** | Not done yet |
| 57 of 60 transfers arrive, 20 each indoors, outdoors, and in a crowd | **Open** | Not done yet |
| A phone without Google Play services (PEER-008) | **Open** | Only tested in code. Nobody had such a phone |

So Week 3 is not finished before the three open rows are done. The next work does not depend on them.

## Problems Found and Fixed

1. When the Bluetooth of one phone began again, the other one waited up to a minute before it asked, although it had already found the phone at its new address. Now it asks at once.
2. When one phone can be found but finds nobody, the other one waited 10 seconds for its question. Now it waits 5. With a working radio, the two devices needed at most 2.

## Refused Traffic

One device sent these on purpose, over the real radio. The connection stayed in the first three cases, and a good message that waited behind them was accepted.

| What was sent | Noted as |
| --- | --- |
| The text of another message, a raised priority, a raised hop limit, a longer life | `notValid`, 4 of 4 |
| A report that everybody can read, a rank that nobody proved, real use mixed with practice, a message that never ends | `notAllowed`, 4 of 4 |
| A message that has expired, and one of a withdrawn device | `tooOld` and `revoked` |
| A connection with a false proof | `notProven` |
| A connection of a withdrawn device | `blocked` |
| A connection of an app with another version | `otherVersion` |
| Practice and real use next to each other for 32 seconds | They never saw each other |

## Run on the Table

20 rounds before the two fixes, Wi-Fi off, normal radio power. In each round the app began anew with a new name, wrote an SOS, and waited for the signed receipt.

| From the start of the round | Middle | Slowest | Within 30 seconds |
| --- | --- | --- | --- |
| The other device is found | 5 seconds | 14 seconds | 20 of 20 |
| Connected, and both proved their device | 7 seconds | 49 seconds | 16 of 20 |
| The signed receipt is here | 9 seconds | 50 seconds | 16 of 20 |

- All four slow rounds were among the first nine. The Bluetooth of the tablet crashed twice in that time, and it could hardly receive before the second crash. The 11 rounds after it connected within 8 seconds.
- After the two fixes, the Bluetooth of the tablet was turned off and on twice during a connection. The devices were connected again after 7 and 4 seconds. The 20 rounds were not repeated.

## Automated Tests

`phone_links_test.dart` has a new test for a phone whose radio begins again. The other tests are listed in `docs/protocol/peer-session-v1.md`.

## Known Limits

- Two devices only, and one of them has a weak Bluetooth chip. A second healthy phone should take its place for the test at three places.
- The devices lay next to each other. Nothing is known yet about 10 m, walls, or a crowd.
- Google's library needs up to 20 seconds when its first attempt at a connection fails. The app cannot shorten that.
- No independent expert has checked the session. The app says so.
- Not tested: three phones, both screens off, Android 8 to 12.
