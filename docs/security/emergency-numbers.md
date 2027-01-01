# Emergency Numbers

The app shows emergency numbers on Help, on the SOS page, and when an SOS could not be saved. A wrong number costs time that somebody may not have, so each number has a source and a check date. A tap on "Numbers for Addis Ababa" shows both.

The list is in `lib/features/emergency_numbers/data/bundled_emergency_numbers.dart`.

## Numbers for Addis Ababa

Checked on 27 December 2026.

| Service | Number | Published by | Confirmed by the service itself |
| --- | --- | --- | --- |
| Ambulance | 907 | [Ethiopian Red Cross Society](https://redcrosseth.org/) | Yes |
| Fire | 939 | [Fire and Disaster Risk Management Commission](https://www.addisfire.gov.et/emergency-contacts) | Yes |
| Police | 991 | [France](https://et.diplomatie.gouv.fr/en/en/node/7), [United Kingdom](https://www.gov.uk/government/publications/ethiopia-information-for-survivors-of-rape-and-sexual-assault/ethiopia-information-for-survivors-of-rape-and-sexual-assault) | **No** |

**The number of the police is an open question.** Public sources disagree:

- 991: the two sources above, updated in February 2026 and December 2025. Both say that 1 leads to the Federal Police and 2 to the police of Addis Ababa.
- 990: the page of the fire commission above.
- 911: the [travel advice of the United Kingdom](https://www.gov.uk/foreign-travel-advice/ethiopia/getting-help).

The app shows 991 and says that the police has not confirmed it. Before the first real use, somebody must ask the police of Addis Ababa and write the answer here.

Other places have other numbers. France names 620 for the police of Dire Dawa.

## Rules

- The app opens the dialler with the number and never calls by itself. It has no permission to call.
- A number needs a source that people can look up. `isConfirmedByService` is true only when the service itself publishes the number.
- Check every number again before a release, and set the new date.
- **A number can change without an update of the app** (SOS-007): whoever runs the server publishes a signed list for the region, see `docs/protocol/public-records-v1.md`. The app uses it when it was checked on the same day as the list above, or later. Phones without internet keep the numbers that they have. So the list above must also be changed, for the next version.
