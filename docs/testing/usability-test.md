# Usability Test With Five People

This is day R5 of the plan. Five people who have never seen RescueMesh try it on a real phone.

**Goal: every one of them saves an SOS in under 10 seconds, without help.**

A person can see the app for the first time only once. If somebody fails, fix the problem and repeat the first task with a new person.

## Before You Begin

- Use the app "RescueMesh test", never the real "rescue" app. It is a separate copy, so nobody sees or changes real reports. Its call buttons open the dialler without a number.
- Choose adults. Do not ask somebody who has just been through a disaster, because the first task describes one.
- Ask each person if you may write down times and what they do. Write no name, only a number from 1 to 5. Take no photo or video of them.
- Tell them that they can stop at any time.

| Person | Condition | How |
| --- | --- | --- |
| 1 | One hand, with noise | Standing, the other hand holds a bag. Play loud street noise or a radio |
| 2 | Bright sun | Outside, sun on the screen, at the brightness the phone chooses |
| 3 | Large text | Text size at 200 %. Best a person who usually needs glasses |
| 4 | TalkBack | Best a person who uses a screen reader every day. Otherwise eyes closed, after 5 minutes of practice in the phone settings, not in RescueMesh. TalkBack may open a lesson of its own when it is switched on. Close it first |
| 5 | Reads Amharic | A native speaker. Also fills in the sheet with the Amharic words |

The test app is a profile build of the `exercise` environment with three lines changed, and the changes are never committed: another `applicationId`, the label "RescueMesh test", and an empty number in `RescueDevicePlugin.kt` where the dialler opens.

Before each person:

1. Open the phone settings, Apps, "RescueMesh test", Storage, and choose "Clear data". The app is then as new.
2. Set the condition.
3. Open the app once, wait until the red field appears, and close it. The very first start takes 5 to 8 seconds, later ones 3, and a person in need has opened the app before.
4. Put the icon of the app in the middle of the start screen.

## What You Say

Read it aloud as it is written. Do not say "hold", "red", or "SOS", because these words give the answer away. Do not help during a task. If somebody asks, say: "Do what you would do if you were alone."

> This is a practice app. Nothing leaves this phone, and nobody is called. I am testing the app, not you. Please say aloud what you think. You can stop at any time.

| Task | Read aloud | Stop when | Passed when |
| --- | --- | --- | --- |
| 1. Ask for help | "Water is rising in your house and you cannot get out. Ask for help with this app. Go." | The screen says "SOS saved on this phone" | Under 10 seconds from "Go", without help |
| 2. What it means | "Do not touch it now. Who knows that you need help?" | They answer | "Nobody yet" or "only this phone". Every other answer is a serious fault |
| 3. End it | "You are safe now. Tell the app." | The SOS is cancelled or has ended | Without help |
| 4. Report | "Go back to the start. You see a fire in a house across the street. Report it." | The screen says "Saved securely on this phone" | Without help. The plan allows 4 taps, without typing |
| 5. Call | "Show me how to call the fire service with this app." | The dialler opens | Without help |
| 6. Signs | Show the nine signs without words. "What does each one mean?" | They have named all nine | At least 7 of 9 are close enough |

Stop task 1 after 60 seconds, and the others after 3 minutes. Then say: "Thank you, that is enough", and go on.

At the end ask: "What was hard? What would you change?"

## What You Write Down

For each person: the time of task 1, what they touched first, yes or no for each task, the wrong signs, and their own words. What they did is more useful than what they say about it.

## Results

The results go into `docs/reviews/usability-review.md`, with numbers instead of names. The repository is public.

| Result | What follows |
| --- | --- |
| All five pass task 1 | The gate of R5 is met |
| One or more need 10 seconds or longer | Look at what they touched first. Fix it, and test with a new person |
| Anybody thinks that help knows | Change the words before anything else |
| A sign is wrong for two or more people | Change the sign, or its colour |

## Afterwards

- Put the text size back and turn TalkBack off.
- Remove "RescueMesh test" from the phone.

## What This Test Cannot Show

Five people find the large problems, not all of them. Nobody in a quiet test is really afraid. The success goal of the plan, 9 of 10 first-time users, needs more people later.
