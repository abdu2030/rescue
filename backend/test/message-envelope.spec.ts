import { readFileSync } from "node:fs";
import { join } from "node:path";

import {
  assertPayloadMatchesHash,
  canTransitionReceiptState,
  isTerminalReceiptState,
  MessageEnvelope,
  payloadHashFor,
  validateMessageEnvelope,
} from "../src/protocol/message-envelope";

interface ProtocolFixture {
  name: string;
  payload: unknown;
  envelope: MessageEnvelope;
}

const fixtureDir = join(__dirname, "..", "..", "docs", "protocol", "fixtures");
const fixtureFiles = [
  "incident-report-envelope.v1.json",
  "public-alert-envelope.v1.json",
];

function readFixture(fileName: string): ProtocolFixture {
  return JSON.parse(
    readFileSync(join(fixtureDir, fileName), "utf8"),
  ) as ProtocolFixture;
}

describe("message envelope fixtures", () => {
  it.each(fixtureFiles)("%s matches the v1 protocol contract", (fileName) => {
    const fixture = readFixture(fileName);

    expect(validateMessageEnvelope(fixture.envelope)).toEqual([]);
    expect(() =>
      assertPayloadMatchesHash(fixture.payload, fixture.envelope),
    ).not.toThrow();
  });

  it("recomputes deterministic payload hashes for test vectors", () => {
    const incident = readFixture("incident-report-envelope.v1.json");
    const alert = readFixture("public-alert-envelope.v1.json");

    expect(payloadHashFor(incident.payload).value).toBe(
      incident.envelope.payloadHash.value,
    );
    expect(payloadHashFor(alert.payload).value).toBe(
      alert.envelope.payloadHash.value,
    );
    expect(incident.envelope.payloadHash.value).not.toBe(
      alert.envelope.payloadHash.value,
    );
  });

  it("keeps receipt transitions truthful", () => {
    expect(canTransitionReceiptState("queued", "relayed")).toBe(true);
    expect(canTransitionReceiptState("relayed", "acknowledged")).toBe(true);
    expect(canTransitionReceiptState("queued", "acknowledged")).toBe(false);
    expect(canTransitionReceiptState("rejected", "queued")).toBe(false);
    expect(isTerminalReceiptState("expired")).toBe(true);
    expect(isTerminalReceiptState("rejected")).toBe(true);
  });

  it("rejects public plaintext mode for non-public audiences", () => {
    const fixture = readFixture("incident-report-envelope.v1.json");
    const envelope: MessageEnvelope = {
      ...fixture.envelope,
      encryption: { mode: "none" },
    };

    expect(validateMessageEnvelope(envelope)).toContain(
      "encryption.mode none is allowed only for public audiences.",
    );
  });
});
