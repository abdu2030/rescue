# Session Between Two Phones v1

When two phones connect, they agree on secret keys, prove to each other which device they are, and say what they can do. Everything after the keys is encrypted. Only then may one phone give reports to the other.

**No independent expert has checked this yet.** The app says so on the page "Nearby phones" (NFR-019). The sentence stays until a review is done.

## What Is Used

RescueMesh has no cryptography of its own for this. It joins two published designs:

| Part | Source |
| --- | --- |
| Keys and encryption | Noise Protocol Framework, revision 34, `Noise_XX_25519_ChaChaPoly_SHA256` |
| Proof of the device inside the handshake | The Noise handshake of libp2p: the signing key of the device signs the Noise key |
| Comparing a short number | "Numeric Comparison" of Bluetooth |
| Library | `org.signal.forks:noise-java:0.1.1`, the copy that Signal keeps. MIT licence, in `assets/licences` |

- The library runs in Kotlin, in `packages/rescue_mesh_transport`. `NoiseSessionTest` checks it against the published test vector for this pattern, byte for byte.
- The keys of Noise are new for each connection, and stay in memory. So somebody who records the radio today and steals a phone tomorrow still cannot read the recording (forward secrecy, PEER-007).
- We found no published review of the library itself. A review of RescueMesh must include it.

## Messages

Each message is one byte with the version, `1`, and then one Noise message. The two phones have the roles "first" and "second". The one with the greater random name is first, whichever phone asked for the connection.

| Number | From | Text inside |
| --- | --- | --- |
| 1 | first | Empty |
| 2 | second | Proof (96 bytes), promise (32 bytes) |
| 3 | first | Proof (96 bytes), number (32 bytes) |
| 4 | second | Number (32 bytes) |
| - | both | What the phone can do, see below. Each phone sends it as soon as it has checked the proof of the other one, so these two can cross |

- The prologue of Noise is `RescueMesh session 1, <network>`. The network is the environment, so an exercise cannot speak with real use.
- **Proof:** the public device key (32 bytes) and an Ed25519 signature (64 bytes) over `rescuemesh-session-key-v1:` and the Noise key of the same phone. It fits this connection only. Nobody can use it again elsewhere.
- **Promise:** SHA-256 over `rescuemesh-promise-v1:` and the number that follows in message 4.
- A proof with one of the seven weak Ed25519 keys is refused. A signature that anybody can write fits them. The same check protects reports.
- No version of the app is released yet. Until then this version number stays 1, and two phones need the same build. After the first release, every change of this order needs a new number.
- Messages 2 and 3 are encrypted. Somebody who only listens learns no device, role, organisation, or battery level (PEER-003).

## What a Phone Can Do

After the proof, and never before (PEER-003), each phone sends the canonical JSON of these fields:

| Field | Value |
| --- | --- |
| `type` | `session.capabilities.v1` |
| `messageVersions` | The versions of the message envelope that it reads |
| `takes` | The payload types that it takes over from other phones |
| `maxMessageBytes` | The largest message with its payload, unpacked. At least 1024, because every phone must be able to take an SOS |
| `maxChunkBytes` | The largest piece of a photo or video. `0` means none |
| `battery` | `enough`, `low` below 20 %, `critical` below 10 %. A phone that charges has enough. Left out when it is not known |
| `space` | `enough`, `low` below 500 MB, `critical` below 200 MB. Left out when it is not known |

- **This version takes nothing.** `takes` is empty and `maxChunkBytes` is `0`, because the app cannot store messages of others yet. A phone must not say more than it does, or others would send for nothing.
- Between two phones, the smaller limit counts. A phone sends only what the other one takes.
- These are claims. They help to choose, and never prove that something was taken. Only a signed receipt does that.
- Battery and space are rough, because exact numbers would help to follow a phone.
- Phones without a common message version part with the reason `otherVersion` (PEER-004). So does a proven phone whose text cannot be read.
- Unknown fields, unknown payload types, and unknown levels are ignored, so a later version can add some. At most 2048 bytes and 32 names per list are read.
- It is said once for each connection. A connection ends after 15 minutes at the latest, so the answer is never older.

**Role and organisation are not in it.** Only phones of the same organisation may see them (PEER-003). A phone could say them only to somebody who has proved the same membership, and nothing can prove that before an organisation registers devices. So every phone nearby counts as a guest, trust level 0. Registration brings a message of its own for this.

The example with its hash is in `fixtures/session-capabilities.v1.json`.

## The Short Number

Both phones show six digits: the first four bytes of SHA-256 over `rescuemesh-comparison-v1:`, the handshake hash of Noise, the number of the first phone, and the number of the second phone, as a number modulo 1,000,000.

- A phone in the middle has two connections with two different hashes. The promise stops it from trying numbers until both people see the same digits. It is right once in a million connections.
- After people compared the number, the phone keeps the device key. From then on the proof alone is enough, and nobody has to compare again.
- Without comparing, the connection is protected against listening, but not against a phone in the middle. An SOS may still pass over it, because it is signed and must reach strangers too.

## When a Phone Is Turned Away

| Reason | When | What the other phone gets |
| --- | --- | --- |
| `otherVersion` | The first byte is not `1` | The single byte `1`, so that it can say the same |
| `otherVersion` | No common message version, or a proven phone says something that cannot be read | What this phone can do, so that it can see the same |
| `notProven` | A message is damaged, a signature is wrong, or a promise is broken | Nothing |
| `blocked` | The person saw another number, or the device was withdrawn | Nothing |
| `silent` | Not everything was said within 10 seconds, or the connection ended | Nothing |
| `failed` | This phone could not do its part | Nothing |

- The page gives the reason in plain words. The phone keeps only how often each reason happened, never which phone it was (PEER-004).
- A phone that is turned away loses its place and is asked again only after a pause.
- At most three messages of a phone are kept until it is proven, none of the proof longer than 512 bytes. Together with the 10 seconds, a stranger cannot fill the memory or hold a place.
- One device has one place, also under two random names.

## Trust

| State | Meaning | Who changes it |
| --- | --- | --- |
| None | A stranger with a proven device key. May connect | - |
| `compared` | A person saw the same number on both phones | The person |
| `blocked` | A person saw another number. Turned away | The person, who can allow it again |
| `revoked` | An organisation withdrew the device. Turned away | Nobody on this phone |

There is no server that registers devices yet. So nothing sets `revoked` today, and there are no certificates of an organisation. The check exists and is tested. Certificates and lists of withdrawn devices come with registration.

## Known Limits

- A phone that connects learns the device key of this one, also when it is a stranger. So somebody with this app can recognise a phone again, although its random name changes. Signed reports show the same key. Turning the search off is the only protection.
- The random name changes every 15 minutes, and connections end for a moment then. When Android lets the phone sleep deeply with the screen off, clocks stand still and the change can be late. It then happens at the next contact with another phone.
- When only one phone is around, somebody can guess that the old and the new name belong together, because one appears when the other disappears.
- If the storage cannot be read, blocked phones are not recognised. Strangers must still be able to pass an SOS on.
- The number proves the phone, not the person who holds it.

## Tests

- `NoiseSessionTest.kt`: published test vector, messages that were changed, repeated, or cut, another environment, and speaking out of turn.
- `phone_handshake_test.dart`: both roles, versions, broken promises, blocked devices, and that nothing is said before the proof.
- `phone_capabilities_test.dart`: the example, later versions, and texts that no phone would send.
- `session_proof_test.dart`: proofs, weak keys, and a fixed example of the six digits.

Run the Kotlin tests with `./gradlew :rescue_mesh_transport:testDebugUnitTest` in `android`.

## Sources

- https://noiseprotocol.org/noise.html
- https://github.com/libp2p/specs/blob/master/noise/README.md
- https://www.bluetooth.com/blog/bluetooth-pairing-part-4/
- https://github.com/signalapp/noise-java
