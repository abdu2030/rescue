import { Logger } from "@nestjs/common";

import {
  GatewayAnswer,
  maxBatchBytes,
  maxBatchMessages,
} from "../src/protocol/gateway-batch";
import {
  decodeCompact,
  maxTextEnvelopeBytes,
  MessageEnvelope,
} from "../src/protocol/message-envelope";
import { RunningServer, startServer } from "./support/running-server";
import { TestPhone, today } from "./support/test-phone";

Logger.overrideLogger(false);

describe("POST /api/mobile/gateway/batch", () => {
  const phone = new TestPhone("rescuemesh test phone");
  const server = new TestPhone("rescuemesh test organisation");
  let running: RunningServer;

  beforeAll(async () => {
    running = await startServer();
  });

  afterAll(() => running.stop());

  const post = (body: string): Promise<Response> =>
    fetch(`${running.address}/api/mobile/gateway/batch`, {
      method: "POST",
      headers: { "content-type": "application/json" },
      body,
    });

  it("answers with a receipt of the key that it was given", async () => {
    const batch = phone.batch([phone.message(today())]);
    const response = await post(JSON.stringify(batch));

    expect(response.status).toBe(200);
    expect(response.headers.get("x-powered-by")).toBeNull();
    const answer = (await response.json()) as GatewayAnswer;
    expect(answer).toEqual({
      type: "gateway.answer.v1",
      batchId: batch.batch.batchId,
      results: [{ outcome: "received", receipt: expect.any(String) }],
    });
    const [result] = answer.results;
    if (result?.outcome !== "received") throw new Error("not received");
    const { envelope } = decodeCompact(
      Buffer.from(result.receipt, "base64url"),
    ) as { envelope: MessageEnvelope };
    expect(envelope.signature.keyId).toBe(server.keyId);
  });

  it("has room for a full batch of the largest messages", async () => {
    // Text of random bytes does not become smaller in the compact form.
    const largest = Buffer.alloc(maxTextEnvelopeBytes).toString("base64url");
    const full = JSON.stringify(
      phone.batch(Array<string>(maxBatchMessages).fill(largest)),
    );

    expect(full.length).toBeLessThan(maxBatchBytes);
    expect((await post(full)).status).toBe(200);
  });

  it.each([
    ["a broken text", "{", 400],
    ["no batch", "{}", 400],
    ["too much", JSON.stringify("a".repeat(maxBatchBytes)), 413],
  ])("says no to %s, and nothing about itself", async (_, body, status) => {
    const response = await post(body);

    expect(response.status).toBe(status);
    expect(await response.text()).not.toMatch(/node_modules|\.[jt]s:|\\src/);
  });

  it("says when a phone may come again", async () => {
    const busy = new TestPhone("a phone with a mistake");
    const nonsense = Array<string>(20).fill("nonsense");
    let response = await post(JSON.stringify(busy.batch(nonsense)));
    for (let i = 0; i < 10; i++) {
      response = await post(JSON.stringify(busy.batch(nonsense)));
    }

    expect(response.status).toBe(429);
    expect(Number(response.headers.get("retry-after"))).toBeGreaterThan(0);
  });
});
