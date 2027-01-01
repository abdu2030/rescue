import { createHash, KeyObject } from "node:crypto";
import { deflateSync } from "node:zlib";

import {
  assertPayloadMatchesHash,
  AttachedFile,
  canonicalizeJson,
  canTransitionReceiptState,
  decodeCompact,
  encodeCompact,
  hasValidSignature,
  isTerminalReceiptState,
  MessageEnvelope,
  openSealed,
  passedOn,
  payloadHashFor,
  pieceBytes,
  receiptStates,
  receiptTrustLevels,
  validateAttachedFile,
  validateDeliveryReceipt,
  validateMessageEnvelope,
} from "../src/protocol/message-envelope";
import { readFixture, testKey, TestPhone } from "./support/test-phone";

const incidentFile = "incident-report-envelope.v1.1.json";
const sosFile = "sos-envelope.v1.1.json";
const sosAnswerFile = "sos-answer-envelope.v1.1.json";
const alertFile = "public-alert-envelope.v1.1.json";
const receiptFile = "delivery-receipt-envelope.v1.1.json";
const correctionFile = "incident-correction-envelope.v1.1.json";
const cancellationFile = "incident-cancellation-envelope.v1.1.json";
const attachmentFile = "incident-attachment-envelope.v1.1.json";

function testCentreKey(label = "rescuemesh test centre"): KeyObject {
  return testKey(label, "x25519");
}

describe("message envelope fixtures", () => {
  it.each([
    incidentFile,
    correctionFile,
    cancellationFile,
    attachmentFile,
    sosFile,
    sosAnswerFile,
    receiptFile,
    alertFile,
  ])("%s matches the v1.1 protocol contract", (fileName) => {
    const fixture = readFixture(fileName);

    expect(validateMessageEnvelope(fixture.envelope)).toEqual([]);
    expect(hasValidSignature(fixture.envelope)).toBe(true);
    expect(() =>
      assertPayloadMatchesHash(
        fixture.sealed ?? fixture.payload,
        fixture.envelope,
      ),
    ).not.toThrow();
  });

  it("notices a changed payload", () => {
    const incident = readFixture(incidentFile);
    const alert = readFixture(alertFile);

    expect(payloadHashFor(incident.payload).value).not.toBe(
      payloadHashFor(alert.payload).value,
    );
    expect(() =>
      assertPayloadMatchesHash(alert.payload, incident.envelope),
    ).toThrow("payload hash mismatch");
  });

  it("refuses numbers that languages write differently", () => {
    expect(canonicalizeJson({ b: 1, a: [true, null] })).toBe(
      '{"a":[true,null],"b":1}',
    );
    expect(() => canonicalizeJson({ latitude: 9.032 })).toThrow();
  });
});

describe("sealed messages", () => {
  it.each([
    incidentFile,
    correctionFile,
    cancellationFile,
    sosFile,
    sosAnswerFile,
  ])("the centre can read %s", (fileName) => {
    const { envelope, sealed, payload } = readFixture(fileName);

    expect(openSealed(envelope, String(sealed), testCentreKey())).toEqual(
      payload,
    );
  });

  it("nobody else can, and nobody can put it into another envelope", () => {
    const { envelope, sealed: text } = readFixture(sosFile);
    const sealed = String(text);
    const other = readFixture(incidentFile);

    expect(() =>
      openSealed(envelope, sealed, testCentreKey("another")),
    ).toThrow();
    expect(() => openSealed(other.envelope, sealed, testCentreKey())).toThrow();
    expect(() =>
      openSealed(
        { ...envelope, messageId: "msg_other" },
        sealed,
        testCentreKey(),
      ),
    ).toThrow();
  });
});

describe("photos and recordings", () => {
  const fixture = readFixture(attachmentFile);
  const travels = fixture.sealed as { file: AttachedFile; sealed: string };

  it("anybody can check the pieces, and only the centre gets the key", () => {
    const data = Buffer.from(
      Array.from({ length: travels.file.bytes }, (_, place) => place % 251),
    );
    const hash = (part: Uint8Array): Buffer =>
      createHash("sha256").update(part).digest();

    expect(validateAttachedFile(travels)).toEqual([]);
    expect(hash(data).toString("base64url")).toBe(travels.file.hash);
    expect(
      Buffer.concat([
        hash(data.subarray(0, pieceBytes)),
        hash(data.subarray(pieceBytes)),
      ]).toString("base64url"),
    ).toBe(travels.file.pieces);
    expect(
      openSealed(fixture.envelope, travels.sealed, testCentreKey()),
    ).toEqual(fixture.payload);
  });

  it.each([
    null,
    "text",
    { file: travels.file },
    { ...travels, note: "x" },
    { ...travels, file: { ...travels.file, kind: "photo" } },
    { ...travels, file: { ...travels.file, bytes: 0 } },
    { ...travels, file: { ...travels.file, bytes: 64 * 1024 * 1024 + 1 } },
    { ...travels, file: { ...travels.file, bytes: pieceBytes } },
    { ...travels, file: { ...travels.file, pieceBytes: 1024 } },
    { ...travels, file: { ...travels.file, hash: "abc" } },
    { ...travels, file: { ...travels.file, pieces: "" } },
  ])("refuses another form: %j", (payload) => {
    expect(validateAttachedFile(payload)).not.toEqual([]);
  });
});

describe("relaying", () => {
  it("keeps the signature valid over four phones", () => {
    let envelope = readFixture(sosFile).envelope;
    for (let phone = 1; phone <= 4; phone++) {
      envelope = passedOn(envelope);
      expect(envelope.hopsMade).toBe(phone);
      expect(validateMessageEnvelope(envelope)).toEqual([]);
      expect(hasValidSignature(envelope)).toBe(true);
    }
  });

  it("rejects a raised limit and a count above the limit", () => {
    const { envelope } = readFixture(sosFile);

    expect(hasValidSignature({ ...envelope, hopLimit: 32 })).toBe(false);
    expect(validateMessageEnvelope({ ...envelope, hopsMade: 8 })).toContain(
      "hopsMade must not be above hopLimit.",
    );
    expect(() => passedOn({ ...envelope, hopsMade: 7 })).toThrow("hop limit");
  });

  it.each([
    { priority: "low" },
    { exercise: false },
    { trustLevel: 4 },
    { expiresAt: "2027-08-05T08:00:00.000Z" },
    { note: "added on the way" },
    { payloadHash: payloadHashFor("other") },
  ])("rejects a message changed on the way: %j", (change) => {
    const envelope = { ...readFixture(sosFile).envelope, ...change };

    expect(hasValidSignature(envelope as MessageEnvelope)).toBe(false);
  });

  it("rejects a valid signature that names another device", () => {
    const { envelope } = readFixture(sosFile);
    const other = readFixture(alertFile).envelope;

    expect(
      hasValidSignature({ ...envelope, logicalClock: other.logicalClock }),
    ).toBe(false);
    expect(hasValidSignature({ ...envelope, signature: other.signature })).toBe(
      false,
    );
  });
});

describe("receipts", () => {
  const receipt = { messageId: "msg_1", state: "received" };

  it("accepts the receipt of the coordination centre", () => {
    const { envelope, payload } = readFixture(receiptFile);

    expect(validateDeliveryReceipt(payload, envelope.trustLevel)).toEqual([]);
    expect(payload).toEqual({
      messageId: readFixture(sosFile).envelope.messageId,
      state: "received",
    });
  });

  it("does not let a carrier speak for the centre", () => {
    expect(validateDeliveryReceipt(receipt, 0)).toEqual([
      "received needs a higher trust level.",
    ]);
    expect(
      validateDeliveryReceipt({ ...receipt, state: "relayed" }, 0),
    ).toEqual([]);
    expect(
      receiptStates.map((state) => receiptTrustLevels[state] ?? null),
    ).toEqual([null, null, 0, 0, 4, 3, 3, null, null, 3, null]);
  });

  it("needs a reason for a refusal, and only then", () => {
    const refusal = { ...receipt, state: "rejected" };

    expect(
      validateDeliveryReceipt({ ...refusal, reason: "duplicate" }, 3),
    ).toEqual([]);
    for (const wrong of [
      refusal,
      { ...refusal, reason: "because" },
      { ...receipt, reason: "duplicate" },
    ]) {
      expect(validateDeliveryReceipt(wrong, 4)).toEqual([
        "reason must be given for a refusal, and only then.",
      ]);
    }
  });

  it.each([null, "received", {}, { ...receipt, state: "queued" }])(
    "rejects something that is not a receipt: %j",
    (payload) => {
      expect(validateDeliveryReceipt(payload, 4)).not.toEqual([]);
    },
  );

  it("rejects added fields and names of built-in properties", () => {
    expect(validateDeliveryReceipt({ ...receipt, note: "x" }, 4)).toEqual([
      "note is not allowed.",
    ]);
    expect(
      validateDeliveryReceipt({ ...receipt, state: "toString" }, 4),
    ).toEqual(["state must be one that needs a receipt."]);
  });
});

describe("envelope rules", () => {
  it("keeps receipt transitions truthful", () => {
    expect(canTransitionReceiptState("queued", "relayed")).toBe(true);
    expect(canTransitionReceiptState("queued", "cancelled")).toBe(true);
    expect(canTransitionReceiptState("relayed", "uploaded")).toBe(true);
    expect(canTransitionReceiptState("relayed", "acknowledged")).toBe(true);
    expect(canTransitionReceiptState("queued", "acknowledged")).toBe(true);
    expect(canTransitionReceiptState("acknowledged", "rejected")).toBe(true);
    expect(canTransitionReceiptState("received", "relayed")).toBe(false);
    expect(canTransitionReceiptState("cancelled", "received")).toBe(false);
    expect(canTransitionReceiptState("rejected", "queued")).toBe(false);
    expect(isTerminalReceiptState("expired")).toBe(true);
    expect(isTerminalReceiptState("cancelled")).toBe(true);
    expect(isTerminalReceiptState("rejected")).toBe(true);
    expect(isTerminalReceiptState("failed")).toBe(false);
  });

  it("accepts plaintext only for public audiences and never unsealed", () => {
    const { envelope } = readFixture(incidentFile);

    expect(
      validateMessageEnvelope({ ...envelope, encryption: { mode: "none" } }),
    ).toContain("encryption.mode none is allowed only for public audiences.");
    expect(
      validateMessageEnvelope({
        ...envelope,
        encryption: { mode: "unsealed" },
      }),
    ).toContain("unsealed messages must not leave the phone that wrote them.");
  });

  it("lets a member write to an organisation that can read it", () => {
    const { envelope } = new TestPhone("member").availability(
      "org_fire",
      "acc_abeba",
      60,
    );

    expect(validateMessageEnvelope(envelope)).toEqual([]);
    expect(validateMessageEnvelope({ ...envelope, trustLevel: 1 })).toContain(
      "member.availability.changed.v1 needs a higher trustLevel.",
    );
  });

  it("lets a guest send an SOS but not a public alert", () => {
    const sos = readFixture(sosFile).envelope;
    const alert = readFixture(alertFile).envelope;

    expect(sos.trustLevel).toBe(0);
    expect(validateMessageEnvelope({ ...alert, trustLevel: 0 })).toContain(
      "public.alert.issued.v1 needs a higher trustLevel.",
    );
    // Every object has something called "constructor".
    for (const payloadType of ["x.v1", "constructor", "__proto__"]) {
      expect(validateMessageEnvelope({ ...sos, payloadType })).toContain(
        "payloadType is not supported.",
      );
    }
  });
});

describe("compact form", () => {
  it("carries an SOS with its signature in less than 1 KB", () => {
    const fixture = readFixture(sosFile);
    const bytes = Buffer.from(fixture.compact ?? "", "base64url");
    const decoded = decodeCompact(bytes);

    expect(bytes.length).toBeLessThan(1024);
    expect(decoded.payload).toEqual(fixture.sealed);
    expect(hasValidSignature(decoded.envelope as MessageEnvelope)).toBe(true);
  });

  it("is written so that it can be read", () => {
    const { envelope, sealed } = readFixture(sosFile);
    const bytes = encodeCompact(envelope, sealed);

    expect(bytes.length).toBeLessThan(1024);
    expect(decodeCompact(bytes)).toEqual({ envelope, payload: sealed });
  });

  it("refuses a small message that unpacks into a huge one", () => {
    const bomb = deflateSync(Buffer.alloc(50 * 1024 * 1024));

    expect(() => decodeCompact(bomb)).toThrow();
  });
});
