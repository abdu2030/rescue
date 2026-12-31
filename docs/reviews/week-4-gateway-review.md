# Week 4 Gateway Review

Date: 2026-12-31
Scope: Week 4 Day 7. An SOS from a phone without internet, over a second phone, to a third one that uploads it. The test with three real phones is still open.

## Gate

| Requirement | Result | Evidence |
| --- | --- | --- |
| A signed SOS travels over several phones to the internet, and the answer comes back | Met in code | `three_phones_test.dart`, and `real_server_test.dart` with the real server |
| Repeated messages change nothing | Met in code | Phones sent a report again when an answer got lost, and the server had it once: `real_server_test.dart` and the tests in `backend/test` |
| A broken video goes on where it was | Met in code | 20 MB over two phones, with five breaks on each way and closed apps |
| Videos never hold up an SOS | Met in code | With videos on all sides of a phone, the SOS had arrived at the next one within 2.8 seconds, see the correction below |
| The same with three real phones | **Open** | Nobody had three phones. The steps are in `docs/testing/android-device-matrix.md` |

So Week 4 is not finished before the open row is done, and neither is Week 3. The next work does not depend on them.

## How It Was Tested

`three_phones_test.dart` puts whole phones next to each other: the real storage, search, conversation, signatures, and upload. Only the clock, the radio, the secret of a connection, and the internet are pretended. The radio finds phones after up to 10 seconds, has one speed for everything that a phone sends and receives, loses connections in the middle of a message, and needs up to 12 seconds until both phones notice that.

| Situation | Result |
| --- | --- |
| Writer, carrier, and a phone with internet that never meets the writer | The SOS arrives over 2 phones. The writer reads "received" only after the carrier came back |
| 12 people in one place write an SOS at the same time, and one phone has internet | All 12 arrived, and all answers were back within a minute. Each phone has only 3 connections |
| Nine phones in a line | The eighth is the last one that gets it. It can upload it, and the answer finds the way back |
| The carrier meets nobody for 73 hours | The SOS is deleted and goes nowhere |
| A phone that plays an old message, and three that it changed | All four refused and counted. The good message behind them arrived |
| Six phones walk around for an hour, with everything below | Every SOS and correction that nobody cancelled arrived, and so did every cancellation. Every writer got the answers |

During a walk, phones meet for about 2 minutes. Connections break after 12 or 40 KB, apps are closed, Bluetooth is switched off, every third answer of the server is lost, and the clocks are wrong by up to an hour. 46 different walks were tried, with 10 SOS in each. At the end of a walk, everybody meets the phone with internet once more, for 5 minutes. None found a mistake. Two of them run with all other tests. More can be tried with `--dart-define=WALKS=40 --dart-define=FIRST_WALK=300`.

To check the tests themselves, eight rules were broken on purpose, one after the other. The tests noticed all eight. Three of them were noticed only by the smaller tests in `test/features/mesh_status`: that messages go before files, that a report stops after its last phone, and that a silent phone makes place for the next one. In the pretended field, something else made up for them, such as the small parts of a video. So the field tests do not replace the smaller ones.

## Problem Found and Fixed

**A photo never arrived when people met for less than two minutes.** A file is checked and stored in pieces of 256 KB. One piece needs more than two minutes over Bluetooth, and everything of it was lost when the connection ended. In a test with meetings of one minute, nothing at all was left after eight of them. Now the phone keeps what it has of a piece, and the next phone goes on there. The same photo of 512 KB arrives in at most seven.

## Correction from Week 5 Day 1

The first version of this review said 2.5 seconds for an SOS beside videos on three connections. The same test then failed on GitHub with 5.4 seconds. It had shown a real weakness, and too few cases had been measured here. Each connection let messages go first, but knew nothing of the videos on the other two. So an SOS could wait behind five parts of videos.

Now a phone handles one part at a time over all its connections, and an SOS with one phone stops the files with all others. 102 SOS needed 0.7 to 2.8 seconds, and 95 of 100 at most 2.1. The one exception is the change of the random name every 15 minutes: all connections begin again then, and an SOS needed up to 15 seconds.

## Known Limits

- A pretended radio knows only the problems that somebody thought of. Google's library, walls, a crowd with real phones, and Android with the screen off are still open.
- A piece that has begun is lost when the app is closed.
- Phones without internet cannot correct their clock. More than an hour was not tried here.
- Photos and videos reach other phones, and not the server yet.
- The server ran only on the computer. There is no place for it on the internet yet.
