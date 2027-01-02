# Initial Threat Model and Safety Boundaries

This document captures the Week 1, Day 3 safety baseline for RescueMesh. It is intentionally conservative because the app may be used during stressful incidents, offline drills, or disaster-response exercises.

## Scope

Covered systems:

- Flutter mobile app.
- NestJS backend, which takes locked reports from phones, and knows accounts and their phones. It runs only on the computers of developers yet.
- Future offline queue, map packages, and mesh delivery adapters. The part that talks to the radio exists, see "Phones Nearby".
- GitHub CI and issue workflow where safety or sensitive data can be exposed accidentally.

Out of scope for this initial model:

- Final cryptographic protocol design for mesh transport.
- Signing in with an identity provider of an organisation. The server has accounts of its own.
- Jurisdiction-specific legal retention schedules.
- Medical, fire, police, or ambulance dispatch authority integration.

## Safety Boundary

RescueMesh does not replace official emergency services.

The product must keep this rule visible in public-facing emergency flows: call official emergency numbers when they are available. RescueMesh can help capture, queue, relay, and coordinate information, but it must not imply that a report has reached an authority unless a durable acknowledgement exists.

Help shows the emergency numbers above everything else, under "Phone working? Call first." Their sources and open questions are in `docs/security/emergency-numbers.md`.

Required wording principles:

- Use "saved", "queued", "relayed", "acknowledged", and "verified" only when the corresponding state is true.
- Do not show "sent", "delivered", "received", or "rescued" without evidence.
- Exercise and staging data must be visibly separated from production.
- Safety instructions must avoid medical, legal, or tactical claims beyond basic protective guidance.

## Data Classification

| Class | Examples | Storage rule | Sharing rule |
| --- | --- | --- | --- |
| Public | App version, generic safety tips, public alert text | May be cached locally. | May be shared publicly. |
| Operational | Incident category, approximate location, assignment status, mesh delivery state, when a member can help, what members say about an emergency | Store only as needed for active incident handling and audit. | Share only inside the relevant organisation, role, and incident scope. |
| Sensitive personal | Name, phone number, exact location, photos, voice notes, device identifiers | Encrypt at rest when persistence is added. Minimise by default. | Share only after consent or legitimate operational authority. |
| Highly sensitive | Medical notes, victim identity, child information, precise home location, credentials, tokens | Avoid collecting unless explicitly required. Encrypt and tightly audit if added later. | Never expose to guest users, public alerts, logs, issue templates, or diagnostics exports. |
| Secret | API keys, passwords, session secrets, invitations, signing keys, service-account files | Never commit. Inject through local env files or protected secret stores. | Never display in UI, logs, reports, or support exports. |

## Actors and Trust Levels

| Actor | Trust level | Intended access |
| --- | --- | --- |
| Guest reporter | Lowest | Create emergency report drafts and view safety guidance only. |
| Citizen | Low | Report incidents, view public alerts, and manage own privacy settings. |
| Volunteer | Medium | Citizen tools plus volunteer assistance context approved by an organisation. |
| Responder | High | Assignments, field updates, mesh state, and operational alerts for assigned scope. |
| Field coordinator | Highest app role | Field map, incidents, teams, alerts, and coordination for authorised organisation scope. |
| Administrator | Highest role of an organisation | Invites and removes members, and blocks their phones. Only over the addresses of the server yet, without screens. |
| Backend operator | Infrastructure trust | Operates service runtime and secrets; must not access incident data without audit. |
| Attacker | Untrusted | May submit false reports, steal devices, scrape logs, replay messages, or abuse public workflows. |

## Role and Organisation Scope

- Every operational record must eventually belong to an organisation, exercise, or personal guest draft scope.
- A user may have different roles in different organisations; role checks must include organisation id, not only user id.
- Cross-organisation incident visibility is denied by default.
- An administrator can limit a member to areas of the organisation. The server then refuses what this person says for another area, and does not show it to them either. It never asks where a phone is.
- The server knows from the assignments who works on which emergency. A member says and reads something about it only for as long, and coordinators only in their areas, see `docs/protocol/incident-changes-v1.md`.
- Exercise organisations must not write into production incident stores.
- Blocking a device stops everything that the server gives to it. Without internet, what it has ends after four days at most.
- Admin operations require audit events and should not be available in guest or citizen UI.

## Guest-Mode Limits

Guest mode exists to reduce friction in emergencies, not to grant broad access.

Guest users may:

- Create a local emergency report draft.
- See, correct, and cancel the SOS and reports that were written on this phone.
- Add incident type, approximate location, description, and optional evidence.
- View basic safety instructions and public alert information already bundled or public.
- Save the public map of an area, see public places on it, mark where they are, and share a place as a text.
- Choose how the app looks, the side of the SOS key, and read what this phone keeps about them.
- Continue later by signing in or joining an organisation when connectivity and identity are available.

Guest users must not:

- View non-public incident lists, assignments, team locations, responder identities, or organisation rosters.
- Download protected map packages or receive authorised sync data.
- Mark reports as acknowledged by authorities.
- Invite users, revoke devices, administer organisations, or export operational datasets.
- Bypass rate limits, local abuse controls, or content moderation of the backend.

Whoever signs in also sees their organisations, roles, and phones. Everything else is still the same as for a guest. The switch to other roles and invented alerts exist only in development builds. `test/app/guest_screens_test.dart` and `test/app/guest_report_test.dart` press every button of a production build and fail when a page appears that is not on the list for guests.

## Abuse Cases and Baseline Controls

| Abuse case | Risk | Baseline control |
| --- | --- | --- |
| Changing or replaying a report on its way | Responders act on false details. | The device key signs the whole envelope including the original hop limit. Receivers drop changed and expired messages, and keep one copy of each. |
| Two reports under one number | Some phones and the centre know another report than the rest, or a real one is held back. | The key of the writer is part of the number, so nobody can take the number of somebody else. From the same writer, the first one stays and the other one is refused. |
| Raising or lowering the count of phones on the way | A report stops too early or travels too long. | Nobody signed the count, but the limit is signed. A phone keeps the copy with the lowest count, so one false copy cannot stop an SOS. Expiry ends the one that travels too long. |
| A date that never expires | An old report stays on its way. | A date before 2026 or in the future is taken, because a phone with a wrong clock can send a real SOS. Each phone still deletes it after 72 hours, and 7 phones are the limit. The app says "Time not known". See "Wrong Clocks" in `docs/protocol/message-envelope-v1.md`. |
| A message that travels without end | It uses radio and battery that an SOS needs. | A message of a guest travels over 7 phones at most, also when its writer signed a higher limit or a time in the future. |
| Stopping the report of somebody else | An SOS does not reach the people who help. | Only a cancellation with the key that signed the report stops it. Every carrier can read the number of the incident, so a cancellation with another key changes nothing. |
| Reading a report on its way | Strangers learn where somebody is alone or hurt. | Reports leave the phone only locked with the key of the coordination centre. Phones that carry them see the time, the urgency, the device, whether it is an SOS, and how large its photos and recordings are. |
| Filling phones with invented messages | Real reports find no room. | Checks before storing, 3 open SOS and 15 reports for each writer, 200 messages in a minute from each phone, at most 10,000 in all, and deletion after 72 hours. A full phone gives up what matters least, so an SOS finds room. Device keys cost nothing, so somebody can still invent many writers. Only registered devices end that. |
| A message that is made to break the app | The app runs out of memory, and nobody nearby can pass reports on. | At most 16 KB come over the radio, unpacking stops at 16 KB too, and a message that cannot be read is refused without ending the connection. |
| Damaged or false pieces of a photo | The centre gets a picture that nobody took, or none. | The writer signs the hash of every piece and of the whole file. A phone stores only pieces that fit, whoever brings them. The beginning of a piece waits in memory without a check, for three files at most. When it was false, that one piece is asked for again. |
| Filling phones with videos | An SOS finds no room, or waits behind a video. | 64 MB for each writer and 200 MB in all, messages before files, small parts that an SOS overtakes, and no files with a low battery or little space. |
| Forging a confirmation | Someone waits for help that nobody sends. | A state changes only with a receipt signed by the phone or server it speaks about. A carrier cannot sign for the coordination centre, and no phone passes on an answer in its name without a proof. A server is believed only when its key is the one that the app knows, whatever address or certificate it has. Refused receipts are logged. |
| Filling the server with invented reports | Real reports find no room, or the server stops. | 512 KB and 20 messages in one request, 200 messages in a minute from each phone, and 100 SOS and 100 other messages in 72 hours from each writer. New device keys cost nothing, so limits for each internet address must stand in front of the server before it can be reached from the internet. |
| Sending an upload again, or changing it on its way | Reports are counted twice, or somebody else gets the blame. | The device key signs the whole batch. A report is stored once for each key and number, and the same request gets the same answer. |
| Learning from the server who was near whom | Somebody follows a person over the phones that carried their report. | The server stores no name of the phone that brought a report, and not over how many phones it came. To recognise a repeated request it keeps a hash for 24 hours that nobody can guess. |
| Pretending that many phones carry a report | The sender trusts a number that one person made up. | The app says that carrying does not mean that help is coming, and keeps at most 50 such receipts per message. |
| False emergency report spam | Responders waste time or miss real incidents. | The backend limits what each phone and each writer sends. Preserve local queued state, flag repeated reports, and require authority acknowledgement before escalation labels. |
| A phone in the middle of two others | It reads or holds back what they exchange. | Signed keys inside an encrypted handshake, and six digits that people compare. Reports have a signature of their own, so nobody on the way can change them. |
| Recognising a phone by its radio | Somebody follows a person who hides. | A random name that changes every 15 minutes, device keys only inside the encryption, and a button that turns the search off. |
| Impersonating responders | Users may trust unsafe instructions. | Accounts only by invitation, roles for each organisation that the server signs, phones that prove their key, and blocking. |
| Guessing a password | A stranger acts as a member of an organisation. | At least 12 characters, scrypt, and ten tries for each address in 15 minutes. The answer and its time say nothing about whether an address has an account. A second factor is missing. |
| Stealing a session | A stranger acts as a member of an organisation. | The secret is in the secure storage of the phone, and the server has only its hash. Inviting, removing, and blocking need the password again. |
| Passing on an invitation | Somebody else gets the role. | It is bound to one address and role, works once, and ends after seven days. The server cannot check who owns the address, so administrators must give the code to the right person. |
| Registering the phone of somebody else | Its reports look like those of another person, or a thief takes it out of the list of its owner. | The phone signs a challenge that counts once. A phone that is active for one account cannot be registered for another one. |
| Stolen phone with an account | Data of an organisation is exposed. | The lock of the phone before every protected page, blocking from another phone or by an administrator, and an end after four days without internet, also when the clock was turned back. |
| Blocking the phone of somebody who needs help | Nobody gets their SOS. | Blocking ends only what a member may do. The server and other phones take the SOS and the reports of a blocked phone as those of a guest. |
| A false page that answers for the server | People are signed out in the middle of an incident. | The app acts only on refusals in the form of the server, over a checked `https` connection. |
| Inventing an alert, or an emergency number | People run into danger, or call somebody who wants money. | An alert, a number, and a setting count only with the signature of a server that the app knows. Alerts of a practice server say so everywhere. A number may only have digits, so no number can change the settings of a phone, and the app never calls by itself. |
| A false or damaged map | People go a wrong way, or the app stops. | The signed record has the size and the hash, and the phone compares every byte before it shows a map. The earlier map stays until then. It never follows to another server, and never stores more than was announced. See `docs/protocol/map-packages-v1.md`. |
| An old or wrong map | Somebody goes to a shelter or over a bridge that is not there any more. | The age is always visible, and after 30 days the app asks for an update. The server can take a map back: phones then show a warning at once, and delete the map after seven days. |
| A shelter that is full, closed, or gone | People walk to a closed door, with children and in danger. | A shelter always says who confirmed it and when. After 6 hours it has a mark and the words "Not confirmed lately". The app names as the nearest one only a place that takes people, never one in a danger area, and prefers one that was confirmed lately. |
| An invented place, or a danger that never ends | People go where somebody waits for them, or stay away from a road for ever. | Places count only with the signature of a server that the app knows. Danger areas and blocked roads end after 30 days at the latest. |
| A link with a position from a stranger | Somebody is led to a place that is a trap. | A `geo:` link only opens a page with the numbers and the distance. It is not marked as a safe place, saved, or passed on. Whoever opens it still sees the danger areas that the phone knows. |
| A position that is false or old | Help goes to the wrong place. | Every position says how exact it is, since when it is true, and where it comes from, and no part may be missing. The app drops a position without an accuracy, and an SOS never gets one that is older than 24 hours. Nothing proves a position: somebody can change what the phone measures, so it counts as much as the words of the same person. See `docs/protocol/positions-v1.md`. |
| Following where a person goes | Somebody learns where a person lives, or hunts them. | The app measures only after the person asked for it or saved an SOS, only on the screen, and stops after two minutes at the latest. It has no permission for the background, and a test fails when a library brings one. It keeps no history. |
| A position that says more than the person wants | The house of a victim of violence is known. | There are four choices, and a report begins with none of them. The area of about 500 m is calculated before anything is stored, and is the same point for everybody there, so that many reports say no more than one, except at the edge of such an area. The choice for an SOS is made before the emergency. When the phone cannot read it, it is exact, because most people want to be found. |
| A direction that is wrong | Somebody walks into the danger. | Direction and distance are a straight line, and the page says that roads may be blocked. When the compass is not exact, the page says so. Without one the arrow is as on a map, and the words name the direction. A mark that was set on a small map is rough: then there is no arrow, the distance says "less than", and a danger area counts also when it only may reach the person. |
| Taking all maps away, by mistake or with access to the server | Nobody finds the way, and there is no internet to load a map again. | Saved maps stay for seven days after the server took them back. A newer one never replaces a map before it was checked, and the person can go back for seven days. |
| Using up the mobile data, the battery, or the room | Money is lost, or an SOS cannot be sent. | Maps load over Wi-Fi unless the person allows one file after reading its size. They stop under 10 % battery, and when less than 200 MB would stay free. |
| Holding back an alert | Somebody does not learn of a danger. | The app says when it asked the last time, and that alerts come only while it is open. It never says that there is no danger. |
| A setting that silences phones | Phones ask too rarely, or until the battery is empty. | The app has the limits built in, and no setting can change anything about an SOS. |
| Cross-organisation data leak | One group sees another group's incidents. | Include organisation scope in every query, sync topic, cache key, and audit event. |
| Reading the task of somebody else | Strangers learn where somebody will be. | Only the person it is for, coordinators, and administrators get an assignment, and each one belongs to one reader for ever. The phone checks the person, the organisation, the area, and the time without internet again before it shows one. |
| Changing what somebody else said about an emergency | Help goes to the wrong place, or too few people come. | Nobody can change or delete a change, also not its writer. A new one names what its writer had seen. Two different answers stay side by side with their writers. Each writer can take back only the own one. Only a coordinator can decide, with a signed change too. Everything stays readable under "Everything that was said". |
| Hiding an answer with a changed app | The others see only one of two answers. | Only the answer of a coordinator can replace several different ones. Whoever claims to have seen less replaces one answer after the other, and each one stays readable with its writer. Answers that replace each other in a circle hide nothing. |
| Reading about emergencies out of curiosity | Strangers learn who is hurt, and where. | Members get what others said only while they have an open assignment for this emergency. When it ends, the phone deletes it. An assignment can never move to another emergency or another person. |
| Speaking for another member | Somebody seems ready to help who is not, or nobody asks a person who is. | Every command is signed by the phone that is signed in, names the person who wrote it, and is for one organisation, or for one of the areas of this person. The server asks for the role and the areas at that moment. It does not matter what the phone was allowed without internet. |
| Repeating or holding back what a member said | An old "I can help" counts again. | Each command counts once. An older one never replaces a newer one, and each one ends by itself. |
| Watching when members are free | Somebody learns the habits of a person, or when nobody is there. | Only coordinators and administrators see it, those with areas only for these, and of each person only the latest one. The audit list shows that somebody wrote about it and when, never what. Nobody can read that list over the internet. |
| Saying later that one never sent a command, or hiding that somebody tried something forbidden | Nobody can find out who did what. | Every accepted command is in the audit list in the same transaction, with the person, the phone, and the number of the command. Refused ones are there with the exact reason, 20 in an hour for each phone. Nothing in the list can be changed or deleted with the server. |
| A false server that answers a member | The phone believes that a command arrived, or shows invented data. | The answers are signed for this phone and this question. The app believes only the key that is built into it. |
| Exercise data mistaken for real incident | Operational confusion. | Keep exercise environment visibly labelled and separated from production backend/data stores. |
| Misleading delivery state | User assumes help is coming when no acknowledgement exists. | Only display delivery/acknowledgement states backed by durable events. |
| Sensitive data in GitHub issues | Personal data or secrets become public. | Issue templates require safety confirmation; CI rejects env/key files; diagnostics exports must be redacted. |
| Malicious map or mesh payload | App crash, spoofed routes, or unsafe instructions. | Future map packages and mesh messages need signatures, schema validation, versioning, and size limits. |
| Backend secret exposure | Service compromise. | Use `.env.example` only, protected CI/CD secrets, no secret logging, and audit dependency tree. |

## Retention Rules

Initial retention policy until jurisdiction-specific rules are defined:

- Guest report drafts: keep locally only until submitted, manually deleted, or expired by the app. Default target expiry: 72 hours after last edit if not submitted.
- Queued incident reports: keep until durable delivery outcome, user deletion where allowed, or operational retention handoff.
- Evidence of a cancelled or refused report: delete 30 days later. Evidence of a report that waits or expired is never deleted automatically. The rules are described in `docs/persistence/local-schema.md`.
- Where somebody marked that they are on the map: only in memory, until they remove it or the app closes. It is never stored, sent, or written to a log.
- Measured positions: only in the message for which the person wanted one, as long as that message. There is no list of them.
- Saved maps: until the person deletes them. An earlier one goes after seven days, and so does one that the server took back.
- Storage that could not be read: keep for 30 days, encrypted as before, then delete.
- Battery levels: keep for seven days on this phone, to measure how much the app uses.
- Locked messages of other people: delete when they expire, and 72 hours after they arrived at the latest. The times when each one arrived go with it. They never say which phone brought it.
- Locked photos and recordings of other people: delete with their report, and as soon as it was cancelled.
- On the server: reports stay as they arrived, locked. Nothing deletes them yet. A schedule must be set with the organisation before real use, see below. Answers to uploads are deleted after 24 hours.
- Delivery events: keep as audit evidence for the related report while the report remains active.
- Diagnostics exports: generate redacted, user-initiated exports only; do not auto-upload.
- Map packages: expire by package metadata and remove when revoked or superseded.
- What an organisation shares: on the phone until signing out or blocking, or until the organisation does not want this phone any more. What the person told it: 7 days after it expired, on the clock of the server.
- Accounts: on the phone until signing out or blocking. On the server the e-mail address, roles, phones with their names and the time when they were last online, and the audit list. Nothing deletes them yet. A schedule must be set with the organisation before real use.
- What members say about an emergency: on the server and on the phones of coordinators for good, because nothing ends an emergency yet. On the phone of a member until the assignment ends, and what they wrote themself until they sign out. A schedule must be set with the organisation before real use.
- When a member can help: on the server only the latest one for each person, organisation, and area, until the next one, or until the person loses the area or leaves the organisation. The number, time, and signature of each command stay for 30 days, so that none counts twice. The audit list keeps for good who wrote a command, from which phone, for which organisation, and when, but not what it said.
- Secrets and tokens: keep only in secure runtime storage; rotate on suspected exposure.
- Production incident records: final schedule must be set with the deploying organisation before launch.

Deletion must be truthful: deleting local data must not claim deletion from backend, other devices, or mesh peers unless confirmed.

## Reports and SOS

- Reports and SOS contain only what the person entered or the phone measured. A report needs a kind and nothing else. A question without an answer stays open and is shown as "Not said yet", never as "no". An SOS carries the battery level, because it tells helpers how long the phone can still be reached. It says where the person is, as exactly as they chose before, and waits 0.3 seconds for that at most.
- An SOS says also that the person does not want to give a position, when that is so. Otherwise nobody would know if the phone failed.
- An SOS tells a better position by itself while its page is open. The page shows what others can read already, and never a position that is not stored yet.
- After an SOS is saved, the app asks what happened, whether the person can move, how many people need help, and whether the danger is still there. Every answer is optional and says something about the health or danger of a person, so it is sensitive personal data like the SOS itself.
- "I am safe now" ends an SOS with a signed message and keeps its history. It asks first, because somebody else may hold the phone.
- Silent mode is for people who hide. It makes this app dark and quiet, and it cannot silence calls or other apps. Help shows the band of an active SOS and the switch, so somebody who takes the phone can see both.
- Until the first attempt to pass it on, a report can be removed from the phone without a trace of its content. After that it can be corrected or cancelled, and both add a signed message. Phones that already have the report keep its history, but do not pass it on any more.
- Cancelling asks first, because it cannot be undone.
- "My reports" shows the reports of this phone without another unlock, also to guests. Anyone who holds the unlocked phone can read, correct, and cancel them. The app lock described in `docs/security/device-security.md` does not cover this screen, because guests use it too.
- "What this phone keeps" says in plain words what is stored, for how long, and what the app cannot do. It names only what this version does. A new feature that keeps something changes this page in the same change.
- An alert looks official, in yellow with the stripes of a danger sign, only when it is from an authority and this phone has checked its signature. The word "official" in a message is not enough. `test/features/alerts/alerts_test.dart` fakes one and must fail to get that look. An alert that ended or was replaced stands below the active ones and shows no advice, because old advice can be wrong.
- The app refuses every receipt that speaks for the coordination centre, except those of the test server in builds that are not for production. It does not carry the others either.
- The page after an SOS and the page after a report follow the receipts, like the report page. So "Only this phone has it" disappears when another phone has signed for it, and nothing that was proven is missing on the page that a person in danger looks at.
- The steps of a report show how many phones carry it and when the first one took it. They never show which phone it was or where it was. The app keeps the signed receipts of its own reports as proofs. Each one names the device that signed it, and no place.

## Evidence Handling

Photos, videos, voice notes, audio files, and documents are sensitive personal data.

- Evidence is optional. A report can always be saved without it.
- Content is encrypted before it is listed as added. Encryption is described in `docs/persistence/local-schema.md`.
- The camera, microphone, and pickers write an unencrypted temporary file inside the app's private storage. It is deleted once stored or refused, and the folder is emptied when the app starts, which covers a crash in between.
- File types are checked from the content, not only the file name. Executables, archives, and unknown types are refused.
- Originals are kept unchanged for their evidential value and may contain a GPS position. Transfer copies and thumbnails of photos are re-encoded without metadata. Other phones get the transfer copy. Only when there is none, the original travels: always for voice notes, audio, and documents, and for a photo or video that could not be made smaller. Both are locked, so only the coordination centre can open them. "What this phone keeps" says that such a photo can contain the place where it was taken.
- Files chosen from the device are marked as imported, and the app makes no claim about when or where they were captured.
- Deleting evidence removes it from this phone only.
- Photos and recordings leave the phone after the text of their report, and never before another phone has signed for it. So a report that nobody has yet can be deleted with everything in it.

Remaining risks: flash storage may keep fragments of the temporary file until they are overwritten, and an attacker who controls an unlocked phone can read evidence through the app.

## Logging and Diagnostics Boundaries

Logs and diagnostics must not include:

- Passwords, session secrets, invitations, API keys, or signing keys.
- Full exact location trails unless explicitly required and redacted.
- Raw photos, audio, or unredacted incident descriptions.
- Victim names, phone numbers, or responder private contact details.

Allowed diagnostics examples:

- App version and environment.
- Device model class and OS version.
- Permission state.
- Redacted queue counts and delivery-state counts.
- Connectivity state and failed endpoint category without secret-bearing URLs.

### Diagnostic report

"Is this phone ready?" can create a diagnostic report as text.

- The app shows the whole report first. It leaves the phone only when the person shares it or saves it as a file.
- It is built only from `PhoneStatus`, `NearbyStatus`, and `ServerStatus`, which have numbers, yes or no answers, and fixed words, but no field for a text, place, name, id, file name, or key. Of the server it gives the time of the last answer and one of four fixed words for a problem, never its address. Of phones nearby it gives only their number, and how often one was turned away for each of five fixed reasons. Of their messages it gives how many reports this phone carries, and how often one was not stored for each of six fixed reasons. A new line needs a new field there.
- Of a storage problem it names the kind, never the message, because messages of the database can quote stored text.
- App version, Android version, and phone model come from the system. The name that the owner gave the phone is not read.
- A test saves reports with planted names, places, a phone number, and a file name. It then searches the report for them and for every id, hash, key, and text in the database and the secure storage.
- To read the state of the network the app declares `ACCESS_NETWORK_STATE`, which Android grants without asking.

## Phones Nearby

After the person allowed it, the app finds phones nearby and connects to up to 3 of them. Both phones then prove which device they are, see `docs/protocol/peer-session-v1.md`. After that, they compare which messages the other one is missing, and hand over locked copies. Only the coordination centre can open these. In a production build there is no key of a centre yet, so no report leaves the phone, and no phone learns that there is one.

- The app explains the permission first. Android asks only after the person pressed "Continue". SOS and reports never wait for the answer, and "Is this phone ready?" does not count a "no" as a problem while the app cannot use the permission.
- From Android 13 on, the permission is "nearby devices". It is declared with `neverForLocation`, so Android keeps places out of what the app gets. Up to Android 12, Android has only the permission "location" for this. The page says so. The same permission is used for a position, so a person who allows the one also allows the other. Searching for phones never measures one.
- The package also declares `ACCESS_WIFI_STATE` and `CHANGE_WIFI_STATE`, which Android grants without asking. The guide of Google ends them at Android 12, but the search does not start on Android 14 without them. The app itself reads and changes nothing about Wi-Fi.
- This phone announces only a random name of eight bytes and a service name for the environment. The random name stays for 15 minutes at most, so that phones nearby recognise this one after a short break. Then the search begins again with a new one, also in the middle of an SOS (PEER-006).
- The radio is on while the app is open. During an SOS it is also on with the screen off, until the SOS ends or is too old. Android then shows a quiet notice. From Android 13 on, the notice is only in the list of active apps, because the app does not ask for notifications yet.
- The person can turn the search off, and the app remembers it. An SOS does not turn it on again. After a start of the app the radio stays off until the app has read this choice.
- While the radio is on, somebody nearby or in the same Wi-Fi can notice that a phone uses this app. For that time the library also replaces the Bluetooth name of the phone with a random one. That is a risk for people who hide. The page "Nearby phones" says so, next to the button that turns the search off.
- Google Play services does the radio work. Google may collect the phone model, the country, the name of the app, and how fast and reliable connections are. The page says so and names the setting that stops it. Google never gets a report.
- Google encrypts the connections too, but does not prove who the other phone is. The app does not rely on it. It has a session of its own with forward secrecy inside.
- A phone that does not prove a device within 10 seconds loses its place, and one device has only one place. A stranger with three real phones, or with an app that invents three devices, can still take every place. So a phone that says nothing for 20 seconds gives up its place when another one waits. A phone that goes on talking keeps it for 15 minutes at most.
- Two people can compare six digits. Only that shows that no phone is in the middle. The page says so, and never calls a phone known without it.
- Every phone that connects learns the public device key of this one, so a stranger with this app can recognise the phone again. It also learns whether battery and space are enough, low, or almost none, never the numbers. With an almost empty battery it gives only critical messages and receipts, which shows the same. The page says both. Somebody who only listens learns neither.
- The list of messages that a phone offers has only short ids that are different in every connection. They tell nothing to a phone that does not have the message itself. A phone that has it learns that this one carries it too. The length of the list shows how much a phone carries. Messages that must stay on the phone are never counted.
- A phone that carries a report cannot read it, but sees when it was written, how urgent it is, which device wrote it, the number of the incident, and whether it is an SOS, a report, a correction, or a cancellation. So somebody who collects messages can see that one device wrote an SOS, and that corrections followed. The page says so.
- A receipt is readable. That of a phone tells everybody who carries it that one device has a message of another one, so these two were near each other or near the same carrier. It goes from the phone that signed it to one phone that carries the same message, and from there only to the author. The carrier deletes it as soon as the author has it, when the coordination centre has answered, and after 72 hours at the latest.
- An answer of the coordination centre may travel over every phone. It tells those phones that the centre has a message of one device, and nothing about the phones in between.
- A phone keeps no list of the phones it met. The column for it stays empty, and the counts of refusals name nobody. How much a phone gave in the last minute, and which messages it refused, are only in memory.
- The person who carries messages for others never sees them. "What this phone keeps" says that they are there.
- A stranger can ask for a list, but gets each part only once. What it writes is limited before it is decrypted, and a phone that breaks the rules is turned away.
- No phone says a role or an organisation. Nothing could prove yet that the other phone may know it.
- A phone keeps the device keys that its person compared or blocked, encrypted like everything else, until the person removes them. It does not keep strangers. It counts how often a phone was turned away for each reason, without the phone.
- No independent expert has checked this protection, and the page says so (NFR-019).

## Over the Internet

When a build has the address of a server and the key of a centre, the phone hands over its own reports and those that it carries, see `docs/protocol/gateway-batch-v1.md`. A production build has no key yet, so it uploads nothing.

- The app declares `INTERNET`, which Android grants without asking. "What this phone keeps" says what goes over the internet and what the server can see.
- Reports are locked before they leave, as for phones nearby. The server has no key for them. It sees what a phone that carries them sees: the time, the urgency, the device of the writer, the number of the incident, and what kind of message it is.
- The server also sees the internet address of the phone and which device uploads, like every server. It stores neither with a report. Its log has only numbers, such as "received: 3". Whoever runs the network or a proxy in front of it can log addresses, so that must be decided before real use.
- The phone sends no name of the app, of Android, or of the phone with a request.
- Outside of development the address must begin with `https`. The app checks certificates as Android does and accepts no others. It does not follow a server to another address, and it reads at most 256 KB of an answer. Only the file of a map may be larger, up to the size that the signed record says.
- A sign-in page of a Wi-Fi network, or a false server with a valid certificate, can hold reports back but not confirm them. The phone then says that it did not reach the coordination centre, and goes on over other phones.
- Whoever signs in tells the server which device is theirs. The server can then see which reports are from this person, and when the phone was online. "Access for organisations" says so before signing in, and "What this phone keeps" says it too. Of guests the server knows only a device id.
- **Every phone asks the server for public records while the app is open**, also that of a guest who never wrote anything: when it is opened, and every 15 minutes. The request names no phone and no person, and the server writes nothing down about it. But the internet address shows that somebody there has the app open. "What this phone keeps" says so.
- **Who loads a map tells the server its internet address and the area.** That can be where the person is, or where they want to go. The request names no phone and no person, and the server writes nothing down about it. "What this phone keeps" says so.
- **The phone tells where its owner is only in an SOS or a report, or when the person shares it.** In a report it is their choice each time. Both are locked for the coordination centre. What a member says about an emergency can hold a position too, and whoever runs the server can read that one.
- The app asks Android itself for the position, and no service of Google or anybody else. Android can use such a service for it, as the owner of the phone set it up. The library that draws the map has its own way to measure, and the app never turns it on.
- A place leaves the app only as a text that the person shares with an app of their choice. "Share where I am" is there only after they marked it, and the text says at what time that was and how rough the mark is. The app does not offer sharing for emergencies, because such a text has no lock.
- Emergencies are on the map only for members who may read them, and only while the account is unlocked. The map says how many people were sent there, and never where somebody is.
- The list of blocked phones is public. It has only ids, which say nothing about the owner. Whoever met a phone before and kept its id can see that it was blocked.
- Uploading uses mobile data. At most 512 KB go in one request, an SOS needs about 1 KB, and photos are not uploaded yet. With "Use little mobile data" a phone of a member fetches nothing by itself over a connection that costs money.
- With the app closed, Android starts it without a screen when something waits, and once an hour for somebody who is signed in. It shows nothing and asks for nothing. The server can see from that when this phone is online. A guest from whom nothing waits has no such job.
- What a member tells an organisation is not locked, because the server has to apply it, see `docs/protocol/synchronisation-v1.md`. `https` protects it on the way, and whoever runs the server can read it. "What this phone keeps" says so.
- **What members say about an emergency goes this way too** (decided on 2027-01-02). It can hold a place and how many people are hurt. So whoever runs the server can read more than from the reports of guests, which stay locked. This counts only for practice: only practice servers have accounts. Before real use it must be decided again, for example whether these changes are locked for the members who work on the emergency.

## Security Requirements for Future Implementation

Before adding persistence, sync, or mesh transport, implement or decide:

- Local encrypted storage strategy for sensitive personal and operational data.
- A second factor and the way back after a forgotten password. Accounts, roles, and blocking exist, see `docs/protocol/accounts-and-devices-v1.md`.
- Audit events for delivery acknowledgement and export. Those for accounts, devices, and commands of members exist.
- The real key of the coordination centre, and who holds it. Reports are locked since Week 3, but only with a test key, see `docs/security/device-security.md`.
- Replay protection and idempotency keys for delivery events of coordinators. Those for reports exist, see `docs/protocol/gateway-batch-v1.md`.
- Who may read what members say about an emergency. The server can read it now, and that is meant only for practice.
- Limits for each internet address, a decision about logs in front of the server, and a retention schedule, before the server can be reached from the internet.
- Data migration plan for retention and deletion rules.

## Open Questions

- Which organisations are supported at launch, and who is authorised to administer them?
- Which jurisdictions define production retention requirements?
- What is the first official acknowledgement source: backend operator, coordinator, responder, or integrated authority system?
- What exact data fields are required for a minimum useful emergency report?
- What device-lock and biometric requirements are acceptable for field responders?