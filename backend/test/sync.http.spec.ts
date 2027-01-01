import { Logger } from "@nestjs/common";

import { AccountStore } from "../src/accounts/account-store";
import { hashOf, newSecret } from "../src/accounts/secrets";
import { Role } from "../src/protocol/authorisation-snapshot";
import { maxBatchBytes } from "../src/protocol/gateway-batch";
import {
  maxTextEnvelopeBytes,
  signerOf,
} from "../src/protocol/message-envelope";
import {
  maxPushCommands,
  SignedAnswer,
  SyncPullAnswer,
  SyncPushAnswer,
} from "../src/protocol/sync-exchange";
import { RunningServer, startServer } from "./support/running-server";
import { compact, TestPhone, today } from "./support/test-phone";

Logger.overrideLogger(false);

describe("synchronisation over HTTP", () => {
  const phone = new TestPhone("rescuemesh test phone");
  const server = new TestPhone("rescuemesh test organisation");
  const fire = "org_fire";
  let running: RunningServer;
  let accounts: AccountStore;

  beforeAll(async () => {
    running = await startServer();
    accounts = running.app.get(AccountStore);
    accounts.addOrganisation(fire, "Fire brigade", new Date());
  });
  afterAll(() => running.stop());

  /** Somebody who signed in on this phone, without the slow part. */
  function signedIn(name: string, role: Role, by: TestPhone): string {
    const now = new Date();
    const session = newSecret();
    const tokenHash = hashOf(session);
    const id = `acc_${name}`;
    const email = `${name}@example.org`;
    accounts.addAccount({ id, email, password: "" }, now);
    accounts.setMembership(id, fire, role, now);
    accounts.addSession({ tokenHash, accountId: id }, now);
    const { deviceId, publicKey } = by;
    const { registration } = by.registration("any");
    accounts.register(
      { id: deviceId, accountId: id, publicKey },
      registration,
      tokenHash,
      now,
    );
    return session;
  }

  const push = (session: string, body: unknown): Promise<Response> =>
    fetch(`${running.address}/api/mobile/sync/push`, {
      method: "POST",
      headers: {
        "content-type": "application/json",
        authorization: `Bearer ${session}`,
      },
      body: JSON.stringify(body),
    });

  const pull = (session: string, query: string): Promise<Response> =>
    fetch(`${running.address}/api/mobile/sync/pull?${query}`, {
      headers: { authorization: `Bearer ${session}` },
    });

  async function read<T>(response: Response, status = 200): Promise<T> {
    expect(response.status).toBe(status);
    expect(response.headers.get("cache-control")).toBe("no-store");
    return (await response.json()) as T;
  }

  const pushOf = (commands: unknown[]): unknown => ({
    type: "sync.push.v1",
    pushId: `push_${"a".repeat(32)}`,
    sentAt: new Date().toISOString(),
    commands,
  });

  it("brings a command to somebody else, until the phone is blocked", async () => {
    const abeba = signedIn("abeba", "volunteer", phone);
    const chief = signedIn("chief", "coordinator", new TestPhone("chief"));
    const message = phone.availability(fire, "acc_abeba", 60, today());
    const body = pushOf([
      { commandId: message.envelope.messageId, message: compact(message) },
    ]);
    const question = `type=sync.pull.v1&organisation=${fire}`;

    const sent = await read<SignedAnswer<SyncPushAnswer>>(
      await push(abeba, body),
    );
    const first = await read<SignedAnswer<SyncPullAnswer>>(
      await pull(chief, question),
    );
    const { cursor } = first.answer;
    const second = await read<SignedAnswer<SyncPullAnswer>>(
      await pull(chief, `${question}&after=${cursor}`),
    );

    for (const { answer, signature } of [sent, first, second]) {
      expect(signerOf(answer, signature)).toBe(server.deviceId);
    }
    expect(sent.answer.results).toMatchObject([{ outcome: "accepted" }]);
    expect(first.answer.changes).toMatchObject([
      { accountId: "acc_abeba", message: compact(message) },
    ]);
    expect(second.answer).toMatchObject({ startsAgain: false, changes: [] });

    accounts.revoke(phone.deviceId, "lost", "acc_abeba", new Date());
    for (const answer of [
      await push(abeba, body),
      await pull(abeba, question),
    ]) {
      expect(await read(answer, 403)).toEqual({
        type: "refusal.v1",
        reason: "deviceRevoked",
      });
    }
  });

  it("refuses nonsense in the form that the app believes", async () => {
    const session = signedIn("dawit", "volunteer", new TestPhone("dawit"));
    const refusal = { type: "refusal.v1", reason: "notValid" };

    expect(await read(await push(session, {}), 400)).toEqual(refusal);
    expect(await read(await pull(session, ""), 400)).toEqual(refusal);
    const twice = "type=sync.pull.v1&organisation=org_a&organisation=org_b";
    expect(await read(await pull(session, twice), 400)).toEqual(refusal);
  });

  it("has room for a full push of the largest messages", async () => {
    const session = signedIn("eden", "volunteer", new TestPhone("eden"));
    const message = Buffer.alloc(maxTextEnvelopeBytes).toString("base64url");
    const full = pushOf(
      Array.from({ length: maxPushCommands }, (_, index) => ({
        commandId: `msg_${String(index).padStart(32, "0")}`,
        message,
      })),
    );

    expect(JSON.stringify(full).length).toBeLessThan(maxBatchBytes);
    const { answer } = await read<SignedAnswer<SyncPushAnswer>>(
      await push(session, full),
    );
    expect(answer.results).toHaveLength(maxPushCommands);
  });
});
