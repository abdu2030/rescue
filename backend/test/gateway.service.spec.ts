import { Logger } from "@nestjs/common";
import { mkdtempSync, readdirSync, readFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

import { GatewayService } from "../src/gateway/gateway.service";
import { MessageStore } from "../src/gateway/message-store";
import { ServerIdentity } from "../src/server-identity/server-identity";
import { SqliteFile } from "../src/storage/sqlite-file";
import {
  GatewayAnswer,
  GatewayRefusal,
  GatewayResult,
  SignedGatewayBatch,
} from "../src/protocol/gateway-batch";
import {
  decodeCompact,
  hasValidSignature,
  MessageEnvelope,
  messageLifetime,
  namesOfKey,
  validateDeliveryReceipt,
  validateMessageEnvelope,
} from "../src/protocol/message-envelope";
import {
  compact,
  fromFixture,
  readFixture,
  testCentre,
  testKey,
  TestMessage,
  TestPhone,
} from "./support/test-phone";

Logger.overrideLogger(false);

const now = new Date("2026-08-05T09:00:00.000Z");
const minute = 60 * 1000;
const day = 24 * 60 * minute;
const writer = new TestPhone("rescuemesh test phone");
const carrier = new TestPhone("another phone");
const refused = (reason: GatewayRefusal): GatewayResult => ({
  outcome: "refused",
  reason,
});

describe("GatewayService", () => {
  let store: MessageStore;
  let gateway: GatewayService;

  function open(path = ":memory:", isExercise = true): void {
    store = new MessageStore(new SqliteFile(path));
    gateway = new GatewayService(
      store,
      new ServerIdentity(testKey("rescuemesh test organisation")),
      { centre: testCentre, isExercise },
    );
  }

  beforeEach(() => {
    open();
  });
  afterEach(() => store.close());

  function take(
    messages: (TestMessage | string)[],
    at = now,
    by = carrier,
  ): GatewayResult[] {
    return gateway.take(by.batch(messages), at).results;
  }

  /** Its numbers are random, so it is never the same. */
  function withoutReceipt(result: GatewayResult): GatewayResult {
    return result.outcome === "received" ? { ...result, receipt: "" } : result;
  }

  function receiptIn(result: GatewayResult | undefined): TestMessage {
    if (result?.outcome !== "received") throw new Error("There is no receipt.");
    return decodeCompact(
      Buffer.from(result.receipt, "base64url"),
    ) as TestMessage;
  }

  it("stores every kind of report and signs that for its writer", () => {
    const messages = [
      "sos-envelope.v1.1.json",
      "sos-answer-envelope.v1.1.json",
      "incident-report-envelope.v1.1.json",
      "incident-correction-envelope.v1.1.json",
      "incident-cancellation-envelope.v1.1.json",
    ].map(fromFixture);

    const results = take(messages);

    expect(results).toHaveLength(messages.length);
    const counters = messages.map(({ envelope: about }, i) => {
      const { envelope, payload } = receiptIn(results[i]);
      expect(validateMessageEnvelope(envelope)).toEqual([]);
      expect(validateDeliveryReceipt(payload, envelope.trustLevel)).toEqual([]);
      expect(hasValidSignature(envelope)).toBe(true);
      expect(payload).toEqual({
        messageId: about.messageId,
        state: "received",
      });
      expect(envelope).toMatchObject({
        audience: { type: "device", deviceId: about.logicalClock.nodeId },
        exercise: true,
        priority: about.priority,
        trustLevel: 4,
        createdAt: now.toISOString(),
        expiresAt: new Date(now.getTime() + 3 * day).toISOString(),
      });
      return envelope.logicalClock.counter;
    });
    expect(counters).toEqual([1, 2, 3, 4, 5]);
  });

  it("answers as the example that the app is tested with", () => {
    const { at, request, answer } = readFixture<{
      at: string;
      request: SignedGatewayBatch;
      answer: GatewayAnswer;
    }>("gateway-batch.v1.json");
    const example = request.batch.messages.map(
      (text) => decodeCompact(Buffer.from(text, "base64url")) as TestMessage,
    );

    const { results, ...rest } = gateway.take(request, new Date(at));

    expect({ ...rest, results: results.map(withoutReceipt) }).toEqual({
      ...answer,
      results: answer.results.map(withoutReceipt),
    });
    for (const [i, result] of answer.results.entries()) {
      if (result.outcome === "refused") continue;
      const [ours, theirs] = [receiptIn(results[i]), receiptIn(result)];
      expect(hasValidSignature(theirs.envelope)).toBe(true);
      expect(theirs.envelope.signature.keyId).toBe(
        ours.envelope.signature.keyId,
      );
      expect(theirs.payload).toEqual(ours.payload);
      expect(theirs.payload).toMatchObject({
        messageId: example[i]?.envelope.messageId,
      });
    }
  });

  it("stores a report once, whoever brings it", () => {
    const sos = writer.message();
    const [first] = take([sos]);
    const travelled = { ...sos, envelope: { ...sos.envelope, hopsMade: 5 } };

    expect(take([travelled, sos], now, writer)).toEqual([first, first]);
    const { deviceId } = writer;
    expect(store.countOf(deviceId, 0, true)).toBe(1);
  });

  it("gives the same answer to a repeated request", () => {
    const batch = carrier.batch([writer.message(), "nonsense"]);
    const answer = gateway.take(batch, now);

    expect(gateway.take(batch, new Date(now.getTime() + minute))).toEqual(
      answer,
    );
    expect(answer.batchId).toBe(batch.batch.batchId);
  });

  it("refuses other content with the number of an earlier request", () => {
    const { batchId } = gateway.take(carrier.batch([writer.message()]), now);
    const other = [writer.message()];

    expect(() => gateway.take(carrier.batch(other, batchId), now)).toThrow(
      expect.objectContaining({ status: 409 }),
    );
    // Another phone can have the same number by chance or on purpose.
    expect(gateway.take(writer.batch(other, batchId), now).results).toEqual([
      expect.objectContaining({ outcome: "received" }),
    ]);
  });

  it("does not store who brought a report", () => {
    const directory = mkdtempSync(join(tmpdir(), "rescuemesh-"));
    store.close();
    open(join(directory, "gateway.sqlite"));
    try {
      const batch = carrier.batch([writer.message()]);
      gateway.take(batch, now);
      const stored = readdirSync(directory)
        .map((name) => readFileSync(join(directory, name), "latin1"))
        .join();
      expect(stored).toContain(writer.deviceId);
      for (const trace of [
        carrier.deviceId,
        batch.signature.keyId,
        batch.signature.publicKey,
        // With this number, everybody could try which device fits the hash.
        batch.batch.batchId,
      ]) {
        expect(stored).not.toContain(trace);
      }
    } finally {
      store.close();
      rmSync(directory, { recursive: true });
      open();
    }
  });

  it("goes on after a restart", () => {
    const folder = mkdtempSync(join(tmpdir(), "rescuemesh-"));
    const path = join(folder, "gateway.sqlite");
    try {
      store.close();
      open(path);
      const sos = writer.message();
      const batch = carrier.batch([sos]);
      const answer = gateway.take(batch, now);
      store.close();

      open(path);
      expect(gateway.take(batch, now)).toEqual(answer);
      expect(take([sos])).toEqual(answer.results);
      const [next] = take([writer.message()]);
      expect(receiptIn(next).envelope.logicalClock.counter).toBe(2);
    } finally {
      store.close();
      rmSync(folder, { recursive: true });
      open();
    }
  });

  it("promises nothing when it could not store everything", () => {
    const [first, second] = [writer.message(), writer.message()];
    jest.spyOn(store, "keepAnswer").mockImplementationOnce(() => {
      throw new Error("The disk is full.");
    });

    expect(() => take([first, second])).toThrow("The disk is full.");
    expect(store.find(first.envelope)).toBeUndefined();
    expect(take([first])).toEqual([
      expect.objectContaining({ outcome: "received" }),
    ]);
  });

  describe("does not store", () => {
    const sos = writer.message();
    const otherText = writer.message().payload;
    const changed = (changes: Partial<MessageEnvelope>): TestMessage => ({
      ...sos,
      envelope: { ...sos.envelope, ...changes },
    });

    it.each<[string, TestMessage | string, GatewayRefusal]>([
      ["what is no message", "nonsense", "notValid"],
      ["what is empty", "", "notValid"],
      [
        "what unpacks to more than any message has",
        compact({ ...sos, payload: "a".repeat(20000) }),
        "notValid",
      ],
      ["a changed text", { ...sos, payload: otherText }, "notValid"],
      ["a changed priority", changed({ priority: "low" }), "notValid"],
      [
        "a message in the name of another phone",
        writer.message({
          logicalClock: { nodeId: carrier.deviceId, counter: 1 },
        }),
        "notValid",
      ],
      ["a readable report", writer.message({}, { text: "?" }), "notAllowed"],
      [
        "a report without a lock",
        writer.message({ encryption: { mode: "unsealed" } }),
        "notValid",
      ],
      [
        "a report for another centre",
        writer.message({
          encryption: { ...sos.envelope.encryption, keyId: "key_org_x" },
        }),
        "notAllowed",
      ],
      ["a real report", writer.message({ exercise: false }), "notAllowed"],
      [
        "a rank that nobody can prove",
        writer.message({ trustLevel: 2 }),
        "notAllowed",
      ],
      [
        "a report that wants to live longer",
        writer.message({ expiresAt: "2026-08-08T08:10:01.000Z" }),
        "notAllowed",
      ],
      [
        "an old report",
        writer.message({
          createdAt: "2026-08-02T09:00:00.000Z",
          expiresAt: now.toISOString(),
        }),
        "tooOld",
      ],
      [
        "a report from the first day that a clock can be right",
        writer.message({
          createdAt: "2026-01-01T00:00:00.000Z",
          expiresAt: "2026-01-04T00:00:00.000Z",
        }),
        "tooOld",
      ],
      [
        "a longer life from a clock that was wrong by years",
        writer.message({
          createdAt: "1970-01-01T00:00:00.000Z",
          expiresAt: "1970-01-04T00:00:00.001Z",
        }),
        "notAllowed",
      ],
      [
        "a photo that is not here",
        fromFixture("incident-attachment-envelope.v1.1.json"),
        "notAllowed",
      ],
      [
        "a photo without the hashes of its pieces",
        writer.message({ payloadType: "incident.attachment.added.v1" }),
        "notAllowed",
      ],
      [
        "a receipt",
        fromFixture("delivery-receipt-envelope.v1.1.json"),
        "notAllowed",
      ],
      [
        "an alert",
        fromFixture("public-alert-envelope.v1.1.json"),
        "notAllowed",
      ],
      [
        "what only a member may say",
        writer.availability("org_fire", "acc_abeba", 60),
        "notAllowed",
      ],
    ])("%s", (_, message, reason) => {
      const good = writer.message();

      expect(take([message, good])).toEqual([
        refused(reason),
        expect.objectContaining({ outcome: "received" }),
      ]);
    });
  });

  it("takes an SOS from a phone whose clock was wrong by years", () => {
    for (const createdAt of [
      "1970-01-01T00:12:00.000Z",
      "2025-12-31T23:59:59.999Z",
    ]) {
      const expiresAt = new Date(Date.parse(createdAt) + messageLifetime);
      const message = writer.message({
        createdAt,
        expiresAt: expiresAt.toISOString(),
      });
      expect(take([message])).toMatchObject([{ outcome: "received" }]);
    }
  });

  it("takes only real reports when it is not for practice", () => {
    store.close();
    open(":memory:", false);

    expect(
      take([writer.message(), writer.message({ exercise: false })]),
    ).toEqual([
      refused("notAllowed"),
      expect.objectContaining({ outcome: "received" }),
    ]);
  });

  it("keeps the first of two messages with one number", () => {
    const first = writer.message();
    const { messageId } = first.envelope;
    const second = writer.message({ messageId });

    const [receipt] = take([first]);
    expect(take([second, first])).toEqual([refused("notValid"), receipt]);
    // Another writer may use the same number.
    expect(take([carrier.message({ messageId })])).toEqual([
      expect.objectContaining({ outcome: "received" }),
    ]);
  });

  it("knows one beginning for each incident of a writer", () => {
    const { audience } = writer.message().envelope;
    const correction = writer.message({
      audience,
      payloadType: "incident.corrected.v1",
    });

    expect(
      take([
        correction,
        writer.message({ audience }),
        writer.message({ audience, payloadType: "incident.report.created.v1" }),
        carrier.message({ audience }),
      ]).map((result) => result.outcome),
    ).toEqual(["received", "received", "refused", "received"]);
  });

  it("has a share for each writer, and one of its own for an SOS", () => {
    const share = GatewayService.mostOfWriter;
    const corrections = Array.from({ length: share + 1 }, () =>
      writer.message({ payloadType: "incident.corrected.v1" }),
    );
    const results: GatewayResult[] = [];
    for (let i = 0; i < corrections.length; i += 20) {
      results.push(...take(corrections.slice(i, i + 20)));
    }

    expect(results.filter((it) => it.outcome === "received")).toHaveLength(
      share,
    );
    expect(results.at(-1)).toEqual(refused("full"));
    expect(take([writer.message(), corrections[0]!])).toEqual([
      expect.objectContaining({ outcome: "received" }),
      results[0],
    ]);
    const later = new Date(now.getTime() + 3 * day);
    const fresh = writer.message({
      payloadType: "incident.corrected.v1",
      createdAt: later.toISOString(),
      expiresAt: new Date(later.getTime() + 3 * day).toISOString(),
    });
    expect(take([fresh], later)).toEqual([
      expect.objectContaining({ outcome: "received" }),
    ]);
  });

  it("slows down a phone that sends too much", () => {
    const brokenBatch = (): SignedGatewayBatch =>
      carrier.batch(Array<string>(20).fill("nonsense"));
    for (let i = 0; i < 10; i++) gateway.take(brokenBatch(), now);

    const soon = new Date(now.getTime() + 20 * 1000);
    expect(() => gateway.take(brokenBatch(), soon)).toThrow(
      expect.objectContaining({ status: 429, seconds: 40 }),
    );
    expect(take([writer.message()], soon, writer)).toHaveLength(1);

    const later = new Date(now.getTime() + minute);
    for (let i = 0; i < 10; i++) gateway.take(brokenBatch(), later);
    expect(() => gateway.take(brokenBatch(), later)).toThrow(
      expect.objectContaining({ status: 429 }),
    );
  });

  it("does not listen to a request that nobody signed", () => {
    const { batch, signature } = carrier.batch([writer.message()]);
    const statusOf = (body: unknown): unknown => {
      try {
        gateway.take(body, now);
        return 200;
      } catch (error) {
        return (error as { status: unknown }).status;
      }
    };
    const signedAnew = (changes: object): unknown => {
      const changed = { ...batch, ...changes };
      return { batch: changed, signature: carrier.sign(changed) };
    };

    expect(statusOf({ batch, signature })).toBe(200);
    const messages = [compact(carrier.message())];
    expect(statusOf({ batch: { ...batch, messages }, signature })).toBe(401);
    expect(statusOf({ batch, signature: writer.sign("another") })).toBe(401);
    const { keyId } = writer;
    expect(statusOf({ batch, signature: { ...signature, keyId } })).toBe(401);
    // Everybody can write a signature that fits this key.
    const point = Buffer.alloc(32);
    point.writeUInt8(1);
    const publicKey = point.toString("base64url");
    const everybody = {
      algorithm: "ed25519",
      keyId: namesOfKey(publicKey).keyId,
      publicKey,
      value: Buffer.concat([point, Buffer.alloc(32)]).toString("base64url"),
    };
    expect(statusOf({ batch, signature: everybody })).toBe(401);

    for (const body of [
      undefined,
      null,
      [],
      { batch },
      { batch, signature, more: 1 },
      { batch, signature: {} },
      signedAnew({ type: "gateway.batch.v2" }),
      signedAnew({ batchId: "bat_1" }),
      signedAnew({ messages: [] }),
      signedAnew({ messages: [1] }),
      signedAnew({ messages: Array<string>(21).fill("a") }),
      signedAnew({ note: "more" }),
    ]) {
      expect(statusOf(body)).toBe(400);
    }
  });
});
