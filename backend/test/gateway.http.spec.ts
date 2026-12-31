import { Logger } from "@nestjs/common";
import type { NestExpressApplication } from "@nestjs/platform-express";
import { mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { AddressInfo } from "node:net";
import { tmpdir } from "node:os";
import { join } from "node:path";

import { createApp } from "../src/create-app";
import {
  GatewayAnswer,
  maxBatchBytes,
  maxBatchMessages,
} from "../src/protocol/gateway-batch";
import {
  decodeCompact,
  maxTextEnvelopeBytes,
  MessageEnvelope,
  messageLifetime,
} from "../src/protocol/message-envelope";
import { testCentre, testKey, TestPhone } from "./support/test-phone";

Logger.overrideLogger(false);

describe("POST /api/mobile/gateway/batch", () => {
  const phone = new TestPhone("rescuemesh test phone");
  const server = new TestPhone("rescuemesh test organisation");
  const folder = mkdtempSync(join(tmpdir(), "rescuemesh-"));
  let app: NestExpressApplication;
  let address: string;

  beforeAll(async () => {
    const serverKeyFile = join(folder, "server.pem");
    writeFileSync(
      serverKeyFile,
      testKey("rescuemesh test organisation").export({
        type: "pkcs8",
        format: "pem",
      }),
    );
    app = await createApp({
      name: "exercise",
      port: 0,
      corsOrigins: [],
      dataDirectory: join(folder, "data"),
      serverKeyFile,
      centre: testCentre,
    });
    await app.listen(0, "127.0.0.1");
    const { port } = app.getHttpServer().address() as AddressInfo;
    address = `http://127.0.0.1:${port}/api/mobile/gateway/batch`;
  });

  afterAll(async () => {
    await app.close();
    rmSync(folder, { recursive: true });
  });

  const post = (body: string): Promise<Response> =>
    fetch(address, {
      method: "POST",
      headers: { "content-type": "application/json" },
      body,
    });

  const today = (): Partial<MessageEnvelope> => {
    const now = Date.now();
    return {
      createdAt: new Date(now).toISOString(),
      expiresAt: new Date(now + messageLifetime).toISOString(),
    };
  };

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
