import { Logger } from "@nestjs/common";

import { NewSession } from "../src/accounts/accounts.service";
import { DeviceView } from "../src/accounts/devices.service";
import {
  NewInvitation,
  OrganisationsService,
} from "../src/accounts/organisations.service";
import { SignedAuthorisationSnapshot } from "../src/protocol/authorisation-snapshot";
import { signerOf } from "../src/protocol/message-envelope";
import { SignedPublicRecords } from "../src/protocol/public-records";
import { RunningServer, startServer } from "./support/running-server";
import { TestPhone, today } from "./support/test-phone";

Logger.overrideLogger(false);

describe("accounts and devices over HTTP", () => {
  const phone = new TestPhone("rescuemesh test phone");
  const server = new TestPhone("rescuemesh test organisation");
  const password = "seven green lanterns";
  let running: RunningServer;

  beforeAll(async () => {
    running = await startServer();
  });
  afterAll(() => running.stop());

  const call = (
    method: string,
    path: string,
    { session, body }: { session?: string; body?: unknown } = {},
  ): Promise<Response> =>
    fetch(`${running.address}${path}`, {
      method,
      headers: {
        ...(body !== undefined && { "content-type": "application/json" }),
        ...(session && { authorization: `Bearer ${session}` }),
      },
      body: body === undefined ? undefined : JSON.stringify(body),
    });

  async function read<T>(response: Response, status = 200): Promise<T> {
    expect(response.status).toBe(status);
    // A list of phones must not stay in a browser or on the way.
    expect(response.headers.get("cache-control")).toBe("no-store");
    return (await response.json()) as T;
  }

  async function register(session: string, by: TestPhone): Promise<Response> {
    const { challenge } = await read<{ challenge: string }>(
      await call("POST", "/api/mobile/devices/challenge", { session }),
    );
    return call("POST", "/api/mobile/devices/register", {
      session,
      body: by.registration(challenge),
    });
  }

  it("goes from the first administrator to a withdrawn phone", async () => {
    const { organisationId, invitation } = running.app
      .get(OrganisationsService)
      .create("Fire brigade", "chief@example.org");
    const chief = await read<NewSession>(
      await call("POST", "/api/mobile/account/join", {
        body: {
          email: "chief@example.org",
          password,
          invitation: invitation.code,
        },
      }),
    );
    const invited = await read<NewInvitation>(
      await call("POST", `/api/organisations/${organisationId}/invitations`, {
        session: chief.session,
        body: { email: "abeba@example.org", role: "responder" },
      }),
      201,
    );
    const credentials = { email: "abeba@example.org", password };
    await read<NewSession>(
      await call("POST", "/api/mobile/account/join", {
        body: { ...credentials, invitation: invited.code },
      }),
    );
    const { session } = await read<NewSession>(
      await call("POST", "/api/mobile/account/sign-in", { body: credentials }),
    );

    const first = await read<SignedAuthorisationSnapshot>(
      await register(session, phone),
    );
    expect(signerOf(first.snapshot, first.signature)).toBe(server.deviceId);
    expect(first.snapshot).toMatchObject({
      deviceId: phone.deviceId,
      exercise: true,
      grants: [{ organisationId, role: "responder" }],
    });
    const limited = await call(
      "PUT",
      `/api/organisations/${organisationId}/members/${first.snapshot.accountId}/regions`,
      { session: chief.session, body: { regionIds: ["region_bole"] } },
    );
    expect(limited.status).toBe(204);
    const second = await read<SignedAuthorisationSnapshot>(
      await call("GET", "/api/mobile/authorisation", { session }),
    );
    expect(second.snapshot.snapshotId).not.toBe(first.snapshot.snapshotId);
    expect(second.snapshot.grants).toMatchObject([
      { organisationId, role: "responder", regionIds: ["region_bole"] },
    ]);
    const { devices } = await read<{ devices: DeviceView[] }>(
      await call("GET", "/api/mobile/devices", { session }),
    );
    expect(devices).toEqual([
      expect.objectContaining({
        deviceId: phone.deviceId,
        state: "active",
        isThisDevice: true,
      }),
    ]);

    const revoked = await call(
      "POST",
      `/api/mobile/devices/${phone.deviceId}/revoke`,
      { session: chief.session, body: { reason: "stolen" } },
    );
    expect(revoked.status).toBe(204);

    // Everybody learns it, without an account.
    const told = await call(
      "GET",
      "/api/mobile/reference?type=public.records.pull.v1",
    );
    const { answer, signature } = await read<SignedPublicRecords>(told);
    expect(signerOf(answer, signature)).toBe(server.deviceId);
    expect(answer.changes).toMatchObject([
      { subject: `device/${phone.deviceId}` },
    ]);
    const nothing = await call("GET", "/api/mobile/reference?type=other");
    expect(await read(nothing, 400)).toEqual({
      type: "refusal.v1",
      reason: "notValid",
    });

    const refused = await call("GET", "/api/mobile/authorisation", { session });
    expect(await read(refused, 403)).toEqual({
      type: "refusal.v1",
      reason: "deviceRevoked",
    });
    // It is the phone of a guest again, and guests have an SOS.
    const sos = await call("POST", "/api/mobile/gateway/batch", {
      body: phone.batch([phone.message(today())]),
    });
    expect(await read(sos)).toMatchObject({
      results: [{ outcome: "received" }],
    });
  });

  /** Every address of the server, also one that is added later. */
  function addresses(): [method: string, path: string][] {
    const { router } = running.app.getHttpAdapter().getInstance() as {
      router: {
        stack: { route?: { path: string; methods: Record<string, boolean> } }[];
      };
    };
    return router.stack.flatMap(({ route }) =>
      Object.keys(route?.methods ?? {}).map((method): [string, string] => [
        method.toUpperCase(),
        (route?.path ?? "").replace(/:\w+/g, "x"),
      ]),
    );
  }

  it("asks everybody to sign in, except at the open addresses", async () => {
    const open = [
      "GET /health",
      "POST /api/mobile/account/join",
      "POST /api/mobile/account/sign-in",
      "POST /api/mobile/gateway/batch",
      "GET /api/mobile/reference",
      "GET /api/mobile/downloads/*path",
    ];
    const all = addresses();
    expect(all.map((address) => address.join(" "))).toEqual(
      expect.arrayContaining(open),
    );
    const closed = all.filter((address) => !open.includes(address.join(" ")));
    expect(closed.length).toBeGreaterThan(10);

    const answers = await Promise.all(
      closed.flatMap(([method, path]) => [
        call(method, path),
        call(method, path, { session: "a".repeat(43) }),
      ]),
    );

    for (const answer of answers) {
      expect(await read(answer, 401)).toEqual({
        type: "refusal.v1",
        reason: "signInNeeded",
      });
    }
  });

  it("says when somebody may try again", async () => {
    const guess = (): Promise<Response> =>
      call("POST", "/api/mobile/account/sign-in", {
        body: { email: "nobody@example.org", password: "guess" },
      });
    const guesses = await Promise.all(Array.from({ length: 10 }, guess));
    expect(new Set(guesses.map(({ status }) => status))).toEqual(
      new Set([401]),
    );

    const stopped = await guess();

    expect(Number(stopped.headers.get("retry-after"))).toBeGreaterThan(800);
    expect(await read(stopped, 429)).toEqual({
      type: "refusal.v1",
      reason: "busy",
    });
  });
});
