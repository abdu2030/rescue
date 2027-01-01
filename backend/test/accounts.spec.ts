import {
  AccountStore,
  AuditAction,
  Session,
} from "../src/accounts/account-store";
import { AccountsService, NewSession } from "../src/accounts/accounts.service";
import { DevicesService, mostDevices } from "../src/accounts/devices.service";
import {
  mostRegions,
  OrganisationsService,
} from "../src/accounts/organisations.service";
import { hashPassword } from "../src/accounts/passwords";
import { RefusalReason } from "../src/accounts/refusal";
import { hashOf } from "../src/accounts/secrets";
import { SignInLimits } from "../src/accounts/sign-in-limits";
import {
  Role,
  SignedAuthorisationSnapshot,
} from "../src/protocol/authorisation-snapshot";
import {
  DeviceCapabilities,
  DeviceRegistration,
  SignedDeviceRegistration,
} from "../src/protocol/device-registration";
import { decodeCompact, signerOf } from "../src/protocol/message-envelope";
import { recordsPullType } from "../src/protocol/public-records";
import { PublicRecordStore } from "../src/public-records/public-record-store";
import { PublicRecords } from "../src/public-records/public-records.service";
import { ServerIdentity } from "../src/server-identity/server-identity";
import { SqliteFile } from "../src/storage/sqlite-file";
import { ChangeStore } from "../src/sync/change-store";
import { readFixture, testKey, TestPhone } from "./support/test-phone";

const now = new Date("2026-08-05T09:00:00.000Z");
const minute = 60 * 1000;
const hour = 60 * minute;
const day = 24 * hour;
const later = (time: number): Date => new Date(now.getTime() + time);

const password = "seven green lanterns";
const identity = new ServerIdentity(testKey("rescuemesh test organisation"));
const phone = new TestPhone("rescuemesh test phone");
const otherPhone = new TestPhone("another phone");
const abebaMail = "abeba@example.org";
const fire = "org_fire";
const water = "org_water";

/** What the refusal says that the work ends with. */
function reasonOf(work: () => unknown): RefusalReason | "none" {
  try {
    work();
    return "none";
  } catch (error) {
    const { reason } = error as { reason?: RefusalReason };
    if (!reason) throw error;
    return reason;
  }
}

async function lateReasonOf(
  work: Promise<unknown>,
): Promise<RefusalReason | "none"> {
  const failure = await work.then(
    () => null,
    (error: Error) => error,
  );
  return reasonOf(() => {
    if (failure) throw failure;
  });
}

describe("accounts and devices", () => {
  let file: SqliteFile;
  let store: AccountStore;
  let accounts: AccountsService;
  let organisations: OrganisationsService;
  let devices: DevicesService;
  let records: PublicRecords;
  let passwordHash: string;

  beforeAll(async () => {
    passwordHash = await hashPassword(password);
  });

  beforeEach(() => {
    file = new SqliteFile(":memory:");
    store = new AccountStore(file);
    accounts = new AccountsService(store);
    organisations = new OrganisationsService(store, new ChangeStore(file));
    records = new PublicRecords(
      new PublicRecordStore(file),
      store,
      new ChangeStore(file),
      identity,
      { isExercise: true },
    );
    devices = new DevicesService(store, identity, records, {
      isExercise: true,
      offlineGrace: 3 * day,
    });
    store.addOrganisation(fire, "Fire brigade", now);
    store.addOrganisation(water, "Water rescue", now);
  });
  afterEach(() => store.close());

  /** Somebody who is signed in, without the slow part. */
  function person(
    name: string,
    roles: Record<string, Role> = {},
    at = now,
  ): Session {
    const id = `acc_${name}`;
    if (!store.account(id)) {
      const email = `${name}@example.org`;
      store.addAccount({ id, email, password: passwordHash }, at);
    }
    for (const [organisationId, role] of Object.entries(roles)) {
      store.setMembership(id, organisationId, role, at);
    }
    const tokenHash = hashOf(`${name} ${Math.random()}`);
    store.addSession({ tokenHash, accountId: id }, at);
    return again({ tokenHash });
  }

  /** The session as the next request finds it. */
  function again({ tokenHash }: Pick<Session, "tokenHash">): Session {
    const session = store.session(tokenHash);
    if (!session) throw new Error("There is no such session.");
    return session;
  }

  function register(
    session: Session,
    by = phone,
    changes: Partial<DeviceRegistration> = {},
    at = now,
  ): SignedAuthorisationSnapshot {
    const { challenge } = devices.challenge(session, at);
    return devices.register(
      again(session),
      by.registration(challenge, changes),
      at,
    );
  }

  function actions(): AuditAction[] {
    return store.auditEvents().map(({ action }) => action);
  }

  describe("joining and signing in", () => {
    function invite(role: Role = "responder", email = abebaMail): string {
      const administrator = person("admin", { [fire]: "administrator" });
      return organisations.invite(administrator, fire, { email, role }, now)
        .code;
    }

    const join = (
      invitation: string,
      changes: Record<string, unknown> = {},
      at = now,
    ): Promise<NewSession> =>
      accounts.join({ email: abebaMail, password, invitation, ...changes }, at);

    it("makes an account with an invitation, and signs in with it", async () => {
      const { accountId, session } = await join(invite());

      expect(accounts.sessionOf(session, now)).toMatchObject({
        accountId,
        deviceId: null,
      });
      expect(store.membershipsOf(accountId)).toEqual([
        expect.objectContaining({
          organisationId: fire,
          organisationName: "Fire brigade",
          role: "responder",
        }),
      ]);
      // Capital letters and spaces around the address do not matter.
      const second = await accounts.signIn(
        { email: " Abeba@Example.org ", password },
        now,
      );
      expect(second.accountId).toBe(accountId);
      expect(second.session).not.toBe(session);
      expect(actions()).toEqual([
        "invitation.created",
        "account.created",
        "invitation.accepted",
        "account.signedIn",
      ]);
    });

    it("takes a code as people write it, one time only", async () => {
      const code = invite();
      expect(code).toMatch(/^[2-9A-Z]{4}-[2-9A-Z]{4}-[2-9A-Z]{4}$/);

      await join(` ${code.toLowerCase().replaceAll("-", " ")} `);

      expect(await lateReasonOf(join(code))).toBe("wrongInvitation");
    });

    it("gives the place to one of two who use a code at once", async () => {
      const code = invite();

      const reasons = await Promise.all([
        lateReasonOf(join(code)),
        lateReasonOf(join(code)),
      ]);

      expect(reasons.sort()).toEqual(["none", "wrongInvitation"]);
    });

    it("says the same to every wrong invitation", async () => {
      const code = invite();
      const old = invite("volunteer", "old@example.org");

      const wrong = await Promise.all([
        lateReasonOf(join("2222-2222-2222")),
        lateReasonOf(join("not a code")),
        lateReasonOf(join(code, { email: "stranger@example.org" })),
        lateReasonOf(join(old, { email: "old@example.org" }, later(7 * day))),
      ]);

      expect(new Set(wrong)).toEqual(new Set(["wrongInvitation"]));
    });

    it("replaces an earlier invitation for the same address", async () => {
      const first = invite("coordinator");
      const second = invite("volunteer");

      expect(await lateReasonOf(join(first))).toBe("wrongInvitation");
      const { accountId } = await join(second);
      expect(store.membershipsOf(accountId)).toEqual([
        expect.objectContaining({ role: "volunteer" }),
      ]);
    });

    it("adds an organisation only with the password of the account", async () => {
      const { accountId } = await join(invite());
      const administrator = person("other", { [water]: "administrator" });
      const invitation = organisations.invite(
        administrator,
        water,
        { email: abebaMail, role: "volunteer" },
        now,
      ).code;

      expect(
        await lateReasonOf(join(invitation, { password: "another password" })),
      ).toBe("wrongCredentials");
      expect((await join(invitation)).accountId).toBe(accountId);
      expect(store.membershipsOf(accountId).map(({ role }) => role)).toEqual([
        "responder",
        "volunteer",
      ]);
    });

    it.each([
      ["too short", "short words"],
      ["always the same", "aaaaabbbbbccccc"],
      ["with the own address", "abeba is my name"],
      ["with the name of the app", "RescueMesh 2026!"],
      ["too long", "a green lantern ".repeat(9)],
    ])("wants another password when it is %s", async (_, password) => {
      expect(await lateReasonOf(join(invite(), { password }))).toBe(
        "weakPassword",
      );
      expect(store.accountWith(abebaMail)).toBeUndefined();
    });

    it("says the same to a wrong password and an unknown address", async () => {
      person("abeba");
      const attempts = await Promise.all([
        lateReasonOf(
          accounts.signIn({ email: abebaMail, password: "wrong" }, now),
        ),
        lateReasonOf(
          accounts.signIn({ email: "nobody@example.org", password }, now),
        ),
      ]);

      expect(attempts).toEqual(["wrongCredentials", "wrongCredentials"]);
      // An address without an account could be anybody's, so it is not kept.
      expect(store.auditEvents()).toEqual([
        expect.objectContaining({
          action: "account.signInRefused",
          actorId: null,
          target: "acc_abeba",
        }),
      ]);
    });

    it("stops somebody who guesses, and lets the owner in later", async () => {
      person("abeba");
      const guess = (password: string, at = now): Promise<string> =>
        lateReasonOf(accounts.signIn({ email: abebaMail, password }, at));
      const guesses = await Promise.all(
        Array.from({ length: SignInLimits.mostTries }, (_, i) =>
          guess(`guess number ${i}`),
        ),
      );
      expect(new Set(guesses)).toEqual(new Set(["wrongCredentials"]));

      expect(await guess(password)).toBe("busy");
      await expect(
        accounts.signIn({ email: abebaMail, password }, later(minute)),
      ).rejects.toMatchObject({ seconds: 14 * 60 });
      expect(await guess(password, later(SignInLimits.time))).toBe("none");
    });

    it.each([
      ["nothing", undefined],
      ["no address", { email: "abeba", password }],
      ["no text", { email: abebaMail, password: 12 }],
      ["an endless text", { email: abebaMail, password: "a".repeat(300) }],
      ["something more", { email: abebaMail, password, role: "administrator" }],
    ])("refuses %s", async (_, body) => {
      expect(await lateReasonOf(accounts.signIn(body, now))).toBe("notValid");
    });

    it("keeps no password and no secret that somebody could use", async () => {
      const code = invite();
      const { session } = await join(code);
      const { challenge } = devices.challenge(
        accounts.sessionOf(session, now),
        now,
      );
      // Everything that is in the file of the server.
      const everything = JSON.stringify([
        store.accountWith(abebaMail),
        store.session(hashOf(session)),
        store.auditEvents(),
      ]);

      for (const secret of [password, code, session, challenge]) {
        expect(everything).not.toContain(secret);
      }
      expect(store.accountWith(abebaMail)?.password).toMatch(
        /^scrypt\$32768\$8\$3\$/,
      );
    });
  });

  describe("sessions", () => {
    async function signedIn(): Promise<string> {
      person("abeba", { [fire]: "responder" });
      const { session } = await accounts.signIn(
        { email: "abeba@example.org", password },
        now,
      );
      return session;
    }

    it("end sooner without a registered phone", async () => {
      const token = await signedIn();
      const use = (at: Date): string =>
        reasonOf(() => accounts.sessionOf(token, at));

      expect(use(later(hour - 1))).toBe("none");
      expect(use(later(2 * hour - 1))).toBe("signInNeeded");
      expect(reasonOf(() => accounts.sessionOf(undefined, now))).toBe(
        "signInNeeded",
      );

      // Somebody who goes on working has to sign in after half a day.
      const busy = await accounts.signIn(
        { email: "abeba@example.org", password },
        now,
      );
      for (let time = 0; time < 12 * hour; time += hour / 2) {
        accounts.sessionOf(busy.session, later(time));
      }
      expect(
        reasonOf(() => accounts.sessionOf(busy.session, later(12 * hour))),
      ).toBe("signInNeeded");
    });

    it("last on a phone that is used, but not for ever", async () => {
      const token = await signedIn();
      register(accounts.sessionOf(token, now));

      for (let time = 0; time < 90 * day; time += 29 * day) {
        expect(accounts.sessionOf(token, later(time)).deviceId).toBe(
          phone.deviceId,
        );
      }
      expect(reasonOf(() => accounts.sessionOf(token, later(90 * day)))).toBe(
        "signInNeeded",
      );
    });

    it("end when the person signs out", async () => {
      const token = await signedIn();
      const session = accounts.sessionOf(token, now);
      register(session);

      accounts.signOut(again(session), now);

      expect(reasonOf(() => accounts.sessionOf(token, now))).toBe(
        "signInNeeded",
      );
      expect(store.device(phone.deviceId)?.state).toBe("signedOut");
    });
  });

  describe("registering a phone", () => {
    it("puts it on the list and says what it may do offline", () => {
      const session = person("abeba", {
        [fire]: "responder",
        [water]: "volunteer",
      });

      const { snapshot, signature } = register(session);

      expect(signerOf(snapshot, signature)).toBe(identity.deviceId);
      expect(snapshot).toEqual({
        type: "authorisation.snapshot.v1",
        snapshotId: expect.stringMatching(/^snap_[0-9a-f]{32}$/),
        deviceId: phone.deviceId,
        accountId: "acc_abeba",
        exercise: true,
        issuedAt: now.toISOString(),
        expiresAt: later(day).toISOString(),
        graceEndsAt: later(4 * day).toISOString(),
        grants: [
          {
            organisationId: fire,
            organisationName: "Fire brigade",
            role: "responder",
            regionIds: [],
            expiresAt: later(4 * day).toISOString(),
          },
          {
            organisationId: water,
            organisationName: "Water rescue",
            role: "volunteer",
            regionIds: [],
            expiresAt: later(4 * day).toISOString(),
          },
        ],
      });
      expect(devices.list(again(session))).toEqual([
        {
          deviceId: phone.deviceId,
          label: "My phone",
          platform: "android",
          appVersion: "0.1.0",
          state: "active",
          registeredAt: now.toISOString(),
          seenAt: now.toISOString(),
          isThisDevice: true,
        },
      ]);
    });

    it("works as the example that the app is tested with", () => {
      const example = readFixture<{
        at: string;
        registration: SignedDeviceRegistration;
        authorisation: SignedAuthorisationSnapshot;
      }>("device-registration.v1.json");
      const session = person("abeba", { [fire]: "responder" });
      store.setRegions("acc_abeba", fire, ["region_addis_bole"]);
      const { registration } = example.registration;
      store.setChallenge(session.tokenHash, {
        hash: hashOf(registration.challenge),
        until: later(minute).getTime(),
      });

      const answer = devices.register(
        again(session),
        example.registration,
        new Date(example.at),
      );

      const { snapshot, signature } = example.authorisation;
      expect(signerOf(snapshot, signature)).toBe(identity.deviceId);
      expect(answer.snapshot).toEqual({
        ...snapshot,
        snapshotId: answer.snapshot.snapshotId,
      });
    });

    it("believes only the signature of the last challenge, once", () => {
      const session = person("abeba");
      const first = devices.challenge(session, now).challenge;
      const second = devices.challenge(session, now).challenge;
      const send = (
        body: SignedDeviceRegistration,
        at = now,
        by = session,
      ): string => reasonOf(() => devices.register(again(by), body, at));

      expect(send(phone.registration(first))).toBe("notProven");
      // The wrong try used up the right one.
      expect(send(phone.registration(second))).toBe("notProven");

      const third = devices.challenge(session, now).challenge;
      expect(send(phone.registration(third), later(5 * minute))).toBe(
        "notProven",
      );

      const fourth = devices.challenge(session, now).challenge;
      expect(send(phone.registration(fourth), now, person("somebody"))).toBe(
        "notProven",
      );
      const { registration } = phone.registration(fourth);
      const { signature } = otherPhone.registration(fourth);
      expect(
        send({
          registration,
          signature: { ...signature, publicKey: phone.publicKey },
        }),
      ).toBe("notProven");

      const fifth = devices.challenge(session, now).challenge;
      expect(send(phone.registration(fifth))).toBe("none");
      expect(send(phone.registration(fifth))).toBe("notProven");
    });

    it.each<[string, Partial<DeviceRegistration>]>([
      ["no name", { label: "" }],
      ["a long name", { label: "a".repeat(41) }],
      ["a name with hidden signs", { label: "My\u202ephone" }],
      ["a name in two lines", { label: "My\nphone" }],
      ["a strange system", { platform: "toaster" as "android" }],
      ["a strange version", { appVersion: "<script>" }],
      ["no capabilities", { capabilities: {} as DeviceCapabilities }],
    ])("refuses %s", (_, changes) => {
      expect(reasonOf(() => register(person("abeba"), phone, changes))).toBe(
        "notValid",
      );
    });

    it("takes names of every language", () => {
      const session = person("abeba");
      register(session, phone, { label: "የእኔ ስልክ" });
      expect(devices.list(again(session))[0]?.label).toBe("የእኔ ስልክ");
    });

    it("does not move a phone while somebody else is signed in on it", () => {
      const owner = person("abeba");
      register(owner);
      const somebody = person("somebody");

      expect(reasonOf(() => register(somebody))).toBe("otherAccount");
      expect(devices.list(again(owner))).toHaveLength(1);

      accounts.signOut(again(owner), now);
      expect(reasonOf(() => register(somebody))).toBe("none");
    });

    it("ends the earlier session of the same phone", () => {
      const before = person("abeba");
      register(before);
      const after = person("abeba");

      register(after, phone, { label: "New name" });

      expect(store.session(before.tokenHash)).toBeUndefined();
      expect(devices.list(again(after))).toEqual([
        expect.objectContaining({ label: "New name", isThisDevice: true }),
      ]);
    });

    it("stops at ten phones", () => {
      const session = person("abeba");
      for (let i = 0; i < mostDevices; i++) {
        register(session, new TestPhone(`phone ${i}`));
      }

      expect(reasonOf(() => register(session))).toBe("tooManyDevices");
      // One that is there already may come again.
      expect(reasonOf(() => register(session, new TestPhone("phone 3")))).toBe(
        "none",
      );
    });

    it("gives a new authorisation only to a registered phone", () => {
      const session = person("abeba", { [fire]: "responder" });
      expect(reasonOf(() => devices.authorisation(session, now))).toBe(
        "notRegistered",
      );
      register(session);

      const { snapshot } = devices.authorisation(again(session), later(day));

      expect(snapshot).toMatchObject({
        issuedAt: later(day).toISOString(),
        grants: [{ role: "responder" }],
      });
      expect(actions()).toEqual(["device.registered", "authorisation.issued"]);
    });
  });

  describe("withdrawing a phone", () => {
    const lost = { reason: "lost" };

    it("lets the owner do it from another phone", async () => {
      person("abeba", { [fire]: "responder" });
      const { session: token } = await accounts.signIn(
        { email: "abeba@example.org", password },
        now,
      );
      register(accounts.sessionOf(token, now));
      const other = person("abeba");
      register(other, otherPhone);

      devices.revoke(again(other), phone.deviceId, lost, now);

      expect(store.isRevoked(phone.deviceId)).toBe(true);
      expect(store.isRevoked(otherPhone.deviceId)).toBe(false);
      // It learns why it gets nothing more, and the key never counts again.
      expect(reasonOf(() => accounts.sessionOf(token, now))).toBe(
        "deviceRevoked",
      );
      expect(reasonOf(() => register(person("abeba")))).toBe("deviceRevoked");
      expect(reasonOf(() => register(person("somebody")))).toBe(
        "deviceRevoked",
      );
      expect(store.auditEvents().at(-1)).toMatchObject({
        at: now.getTime(),
        action: "device.revoked",
        actorId: "acc_abeba",
        organisationId: null,
        target: phone.deviceId,
        detail: "lost",
      });
      // A second time changes nothing.
      devices.revoke(again(other), phone.deviceId, { reason: "stolen" }, now);
      expect(actions().filter((it) => it === "device.revoked")).toHaveLength(1);
    });

    it("lets administrators of the owner do it, and nobody else", () => {
      register(person("abeba", { [fire]: "responder" }));
      const attempt = (session: Session): string =>
        reasonOf(() => devices.revoke(session, phone.deviceId, lost, now));

      expect(attempt(person("stranger"))).toBe("notFound");
      expect(attempt(person("mate", { [fire]: "coordinator" }))).toBe(
        "notFound",
      );
      expect(attempt(person("neighbour", { [water]: "administrator" }))).toBe(
        "notFound",
      );
      expect(store.isRevoked(phone.deviceId)).toBe(false);
      expect(attempt(person("chief", { [fire]: "administrator" }))).toBe(
        "none",
      );
      expect(store.isRevoked(phone.deviceId)).toBe(true);
    });

    it("asks for the password again after ten minutes", async () => {
      register(person("abeba"));
      const other = person("abeba");
      const attempt = (at: Date): string =>
        reasonOf(() => devices.revoke(again(other), phone.deviceId, lost, at));

      expect(attempt(later(10 * minute))).toBe("passwordNeeded");
      expect(
        await lateReasonOf(
          accounts.confirm(other, { password: "wrong" }, later(10 * minute)),
        ),
      ).toBe("wrongCredentials");
      expect(attempt(later(10 * minute))).toBe("passwordNeeded");
      await accounts.confirm(other, { password }, later(10 * minute));
      expect(attempt(later(11 * minute))).toBe("none");
    });

    it("tells all other phones, and neither whose it was nor why", () => {
      const owner = person("abeba");
      register(owner);
      devices.revoke(owner, phone.deviceId, { reason: "stolen" }, now);
      devices.revoke(owner, phone.deviceId, { reason: "stolen" }, now);

      const page = records.page({ type: recordsPullType }, now);

      const [change, ...others] = page.answer.changes;
      expect(others).toEqual([]);
      if (!change || "removed" in change) throw new Error("It is there.");
      expect(change.subject).toBe(`device/${phone.deviceId}`);
      const { payload } = decodeCompact(
        Buffer.from(change.message, "base64url"),
      );
      expect(payload).toEqual({ deviceId: phone.deviceId });
    });

    it("is not done when nobody can be told", () => {
      register(person("abeba"));
      jest.spyOn(records, "tellRevoked").mockImplementation(() => {
        throw new Error("The disk is full.");
      });
      expect(() =>
        devices.revoke(person("abeba"), phone.deviceId, lost, now),
      ).toThrow("full");
      expect(store.device(phone.deviceId)?.state).toBe("active");
      expect(actions()).not.toContain("device.revoked");
    });

    it("still works after the thief signed out on it", () => {
      const thief = person("abeba");
      register(thief);
      accounts.signOut(again(thief), now);

      const owner = person("abeba");
      expect(devices.list(owner)).toEqual([
        expect.objectContaining({ state: "signedOut" }),
      ]);
      devices.revoke(owner, phone.deviceId, { reason: "stolen" }, now);
      expect(store.isRevoked(phone.deviceId)).toBe(true);
    });

    it("needs a reason that it knows", () => {
      register(person("abeba"));
      for (const body of [{}, { reason: "why not" }, undefined]) {
        expect(
          reasonOf(() =>
            devices.revoke(person("abeba"), phone.deviceId, body, now),
          ),
        ).toBe("notValid");
      }
    });
  });

  describe("administrators", () => {
    it("see and change only their own organisation", () => {
      const chief = person("chief", { [fire]: "administrator" });
      const member = person("abeba", { [fire]: "responder" });
      person("stranger", { [water]: "responder" });
      register(member);

      expect(organisations.members(chief, fire)).toEqual([
        {
          accountId: "acc_abeba",
          email: "abeba@example.org",
          role: "responder",
          regionIds: [],
          since: now.toISOString(),
        },
        expect.objectContaining({ accountId: "acc_chief" }),
      ]);
      expect(organisations.devices(chief, fire)).toEqual([
        expect.objectContaining({
          accountId: "acc_abeba",
          deviceId: phone.deviceId,
          state: "active",
        }),
      ]);

      const invitation = { email: "new@example.org", role: "administrator" };
      for (const [session, organisationId] of [
        [chief, water],
        [chief, "org_unknown"],
        [member, fire],
        [person("coordinator", { [fire]: "coordinator" }), fire],
      ] as const) {
        const attempts = [
          (): unknown => organisations.members(session, organisationId),
          (): unknown => organisations.devices(session, organisationId),
          (): unknown =>
            organisations.invite(session, organisationId, invitation, now),
          (): unknown =>
            organisations.remove(session, organisationId, "acc_chief", now),
          (): unknown =>
            organisations.setRegions(
              session,
              organisationId,
              "acc_chief",
              { regionIds: [] },
              now,
            ),
        ].map(reasonOf);
        expect(new Set(attempts)).toEqual(new Set(["notAllowed"]));
      }
    });

    it("need the password again for what changes who may do what", () => {
      const chief = person("chief", { [fire]: "administrator" });
      person("abeba", { [fire]: "responder" });
      const body = { email: "new@example.org", role: "responder" };
      const at = later(10 * minute);
      const regions = { regionIds: [] };

      expect(
        reasonOf(() =>
          organisations.setRegions(chief, fire, "acc_abeba", regions, at),
        ),
      ).toBe("passwordNeeded");
      expect(reasonOf(() => organisations.invite(chief, fire, body, at))).toBe(
        "passwordNeeded",
      );
      expect(
        reasonOf(() => organisations.remove(chief, fire, "acc_abeba", at)),
      ).toBe("passwordNeeded");
    });

    it.each([
      { email: "new@example.org", role: "king" },
      { email: "new", role: "responder" },
      { email: "new@example.org" },
      { email: "new@example.org", role: "responder", organisation: water },
    ])("cannot invite %j", (body) => {
      const chief = person("chief", { [fire]: "administrator" });
      expect(reasonOf(() => organisations.invite(chief, fire, body, now))).toBe(
        "notValid",
      );
    });

    it("limit a member to areas, and take the limit away", async () => {
      const chief = person("chief", { [fire]: "administrator" });
      const member = person("abeba", {
        [fire]: "volunteer",
        [water]: "volunteer",
      });
      register(member);
      const limit = (regionIds: unknown, accountId = "acc_abeba"): unknown =>
        organisations.setRegions(chief, fire, accountId, { regionIds }, now);
      const areas = (): unknown => {
        const { snapshot } = devices.authorisation(again(member), now);
        return snapshot.grants.map(({ regionIds }) => regionIds);
      };

      limit(["region_bole", "region_arada"]);

      expect(store.auditEvents().at(-1)).toMatchObject({
        action: "member.regionsChanged",
        actorId: "acc_chief",
        organisationId: fire,
        target: "acc_abeba",
        detail: "region_arada region_bole",
      });
      // In the organisation of this administrator, and nowhere else.
      expect(areas()).toEqual([["region_arada", "region_bole"], []]);
      expect(organisations.members(chief, fire)).toMatchObject([
        { regionIds: ["region_arada", "region_bole"] },
        { regionIds: [] },
      ]);

      // A higher role does not open the other areas.
      const invitation = organisations.invite(
        chief,
        fire,
        { email: abebaMail, role: "coordinator" },
        now,
      ).code;
      await accounts.join({ email: abebaMail, password, invitation }, now);
      expect(areas()).toEqual([["region_arada", "region_bole"], []]);

      expect(reasonOf(() => limit([], "acc_nobody"))).toBe("notFound");
      for (const wrong of [
        undefined,
        "region_bole",
        ["bole"],
        ["region_"],
        ["region_Bole"],
        [1],
        [["region_bole"]],
        ["region_bole", "region_bole"],
        Array.from({ length: mostRegions + 1 }, (_, n) => `region_${n}`),
      ]) {
        expect(reasonOf(() => limit(wrong))).toBe("notValid");
      }
      expect(areas()).toEqual([["region_arada", "region_bole"], []]);
      limit(Array.from({ length: mostRegions }, (_, n) => `region_${n}`));
      limit([]);
      expect(areas()).toEqual([[], []]);
    });

    it("take a role away, also from a phone that asks later", () => {
      const chief = person("chief", { [fire]: "administrator" });
      const member = person("abeba", {
        [fire]: "responder",
        [water]: "volunteer",
      });
      register(member);

      organisations.remove(chief, fire, "acc_abeba", now);

      const { snapshot } = devices.authorisation(again(member), now);
      expect(snapshot.grants.map((grant) => grant.organisationId)).toEqual([
        water,
      ]);
      expect(
        reasonOf(() => organisations.remove(chief, fire, "acc_abeba", now)),
      ).toBe("notFound");
    });

    it("never leave an organisation without one of them", () => {
      const chief = person("chief", { [fire]: "administrator" });
      const remove = (accountId: string): string =>
        reasonOf(() => organisations.remove(chief, fire, accountId, now));

      expect(remove("acc_chief")).toBe("lastAdministrator");
      person("second", { [fire]: "administrator" });
      expect(remove("acc_chief")).toBe("none");
    });

    it("cannot give up their role with an invitation either", async () => {
      const email = "chief@example.org";
      const { invitation } = organisations.create(
        "Search and rescue",
        email,
        "org_search",
        now,
      );
      const join = (code: string): Promise<NewSession> =>
        accounts.join({ email, password, invitation: code }, now);
      const { session } = await join(invitation.code);
      const { code } = organisations.invite(
        accounts.sessionOf(session, now),
        "org_search",
        { email, role: "volunteer" },
        now,
      );

      await expect(join(code)).rejects.toMatchObject({
        reason: "lastAdministrator",
      });
      expect(
        store.membersOf("org_search").map(({ role }) => role),
      ).toStrictEqual(["administrator"]);
    });
  });

  it("begins an organisation with an invitation for its administrator", async () => {
    const { organisationId, invitation } = organisations.create(
      "Red Cross of Bole",
      "chief@example.org",
      undefined,
      now,
    );
    const { accountId } = await accounts.join(
      { email: "chief@example.org", password, invitation: invitation.code },
      now,
    );

    expect(store.membershipsOf(accountId)).toEqual([
      expect.objectContaining({ organisationId, role: "administrator" }),
    ]);
    for (const [name, email, id] of [
      ["", "chief@example.org", undefined],
      ["Name", "chief", undefined],
      ["Name", "chief@example.org", "Not an id"],
    ] as const) {
      expect(reasonOf(() => organisations.create(name, email, id))).toBe(
        "notValid",
      );
    }
  });

  it("never changes or loses what was written down", () => {
    register(person("abeba"));

    for (const sql of [
      "DELETE FROM audit_events",
      "UPDATE audit_events SET actor_id = 'acc_somebody'",
    ]) {
      expect(() => file.run(sql)).toThrow("Audit events never change.");
    }
    expect(store.auditEvents()).toHaveLength(1);
  });
});
