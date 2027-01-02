# Week 5 Synchronisation Review

Date: 2027-01-02
Scope: Week 5 Day 7. Everything that can go wrong between the phones of an organisation and its server: broken lines, repeated questions, half answers, a server that dies, wrong clocks, people who write at the same moment, old roles, blocked phones, and the way of an answer back to the writer.

## Gate

| Requirement | Result | Evidence |
| --- | --- | --- |
| What waits is sent when there is internet again, and counts once | Met in code | Every kind of broken line at every step of a round, and random days: `bad_line_test.dart` |
| What is new is applied safely | Met in code | A new phone of the same person always showed the same as the one that was there all day |
| Several people write at the same time, and nothing gets lost | Met in code | Six phones at the same moment: all six answers are on all seven phones |
| A blocked phone gets nothing new | Met in code | It tried with every kind of broken line, and with a copy of its session |
| The answer of the server comes back to the phone that wrote a report | Met in code | Over two other phones, whatever broke on the way |
| The same with real phones on a real network | **Open** | No phone was connected, and the server has no place on the internet yet |

## How It Was Tested

Two tests use the real code of the app and the built server together. They start the server by themselves, each with a key and data of its own, see "App and Server Together" in `docs/environments.md`. They run on GitHub for every pull request. Until now this needed a person who started the server.

Between the phones and the server lies a line that the test can break:

| What happens to a question | What the phone knows |
| --- | --- |
| It never reaches the server | No answer |
| The server did it, and its answer is lost | No answer |
| Half of the answer arrives | No answer |
| The server gets the question twice | The answer |
| The page of a Wi-Fi network answers | Something that is not the server |
| Something in front of the server says "502" | No answer |
| The server is killed in the middle of its work | No answer, and the server starts again with the same data |

**Every break at every step.** A round has three steps: ask what the phone may do, send, fetch. Each kind of break was tried at each step. The note arrived once every time, and the phone said "received" only after the server had confirmed it.

**Random days.** A day has 120 steps. In each one somebody writes a note, assigns something, says "I can help", closes the app, gets a wrong clock, or phones ask the server. 45% of all questions break, and the server is killed up to four times while it takes something. Clocks are wrong by 12 minutes to 400 days, or start in 1972. One of the four people leaves the organisation, and another one gets other areas twice. In the evening the line is good and the clocks are right. Then these have to be true:

- Nothing waits any more. Everything was received, or refused for a good reason.
- The coordinator has every note that the server took, and no other one.
- Of the person who worked on the emergency all day, every note arrived.
- A new phone of the same person gets exactly what the old one has.
- The audit list of the server has each accepted command once, and no command that no phone knows about.

Eight different days were tried with the final version, and all of this was true. Two of them run on GitHub every time.

**Clocks.** Each rule about a wrong clock has a test of its own, in the app and in the server.

To check the tests themselves, rules were broken on purpose, one after the other, see [below](#breaking-rules-on-purpose).

## Problems Found and Fixed

**1. An SOS from a phone that had lost the date was thrown away.** When the battery was empty, a phone can start in 1970 or 2019. In the Ethiopian calendar the year is seven or eight years less, so a date that somebody sets by hand can be wrong by that much. The SOS then looked years old. Other phones and the server refused it, and it ended at once when the clock was right again. Now a date before 2026 means "nobody knows when". Such a report goes its way like every other one, stands on top of the list, and the app says "Time not known". The rules are in "Wrong Clocks" in `docs/protocol/message-envelope-v1.md`.

**2. A wrong year for a moment deleted what waited for the server.** When the clock was more than a week ahead, the phone took the notes that waited for old ones and deleted them, before they were sent. Found by the random days. Now the phone deletes them by the time of the server.

**3. After a clock that was ahead, a member could not work for the organisation for up to an hour.** The phone had ended the role because of the wrong time, and did not ask the server again when the time was right. Now it asks at once, in the exchange with the server and on the account page.

Nothing was found in these, and no code was changed for them: repeated questions, lost and half answers, a server that is killed, people who write at the same moment, old roles, and blocked phones.

## Breaking Rules on Purpose

25 rules of the app and 8 of the server were broken, one after the other, each in a copy of the code. At first the tests did not notice three of them: that the phone asks for the rights at once, that a photo ends with its report, and that nothing begins to age while the clock is still wrong. They have better tests now. That also showed that the account page had a wait of its own, which was fixed. In the end all 33 were noticed.

## Known Limits

- **A clock that is wrong by some days is not noticed.** An SOS that was "written" four days ago is refused as too old, as before. Only a date before 2026 is known to be wrong.
- A phone whose clock is far ahead refuses what others write, and deletes what it carries for them, and unfinished drafts. Its own reports and notes stay.
- A phone with a date years back cannot open a secure connection to a server, because certificates look as if they were not valid yet. Its SOS then goes over other phones only. The tests use a server without such a certificate.
- When nobody is signed in, the phone does not know the time of the server, and deletes old notes by its own clock.
- What somebody said about being able to help, or a new assignment, is refused when the phone had lost the date. The person sees that it did not arrive and has to say it again.
- When a role is taken away while somebody writes a note without internet, the server refuses the note. The person sees that. Nobody else learns what was in it.
- A blocked phone without internet does not know it. It shows what it has for four days at most.
- The server was killed, and the computer under it never lost its power. What its disk does then was not tried.
- One phone asks one question at a time here. Thousands of phones at the same moment were not tried. The plan has performance tests for that later.

## Tests

- `test/app/bad_line_test.dart` and `test/app/real_server_test.dart`: the app and the real server.
- `test/core/persistence/unknown_times_test.dart`: reports and photos without a known time.
- `stored_sync_stock_test.dart`, `organisation_sync_test.dart`, `account_keeper_test.dart`, `account_screen_test.dart`, `stored_incident_tracking_test.dart`, `storage_recovery_test.dart`, `time_text_test.dart`: the other rules about clocks in the app.
- `gateway.service.spec.ts` and `sync.service.spec.ts` in `backend/test`: the same on the server.
