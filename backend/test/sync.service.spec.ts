import { randomBytes } from "node:crypto";

import {
  AccountStore,
  AuditEvent,
  Session,
} from "../src/accounts/account-store";
import { OrganisationsService } from "../src/accounts/organisations.service";
import { RefusalReason } from "../src/accounts/refusal";
import { UploadLimits } from "../src/gateway/upload-limits";
import { Role } from "../src/protocol/authorisation-snapshot";
import {
  maxTextEnvelopeBytes,
  MessageEnvelope,
  messageLifetime,
  signerOf,
} from "../src/protocol/message-envelope";
import {
  CommandResult,
  maxPullChanges,
  maxPullSize,
  maxPushCommands,
  SyncPullAnswer,
  SyncPush,
  SyncPushAnswer,
} from "../src/protocol/sync-exchange";
import { ServerIdentity } from "../src/server-identity/server-identity";
import { SqliteFile } from "../src/storage/sqlite-file";
import { ChangeStore } from "../src/sync/change-store";
import { SyncService } from "../src/sync/sync.service";
import {
  compact,
  readFixture,
  testKey,
  TestMessage,
  TestPhone,
} from "./support/test-phone";

/** When the messages of the test phones are written. */
const written = new Date("2026-08-05T08:10:00.000Z");
const minute = 60 * 1000;
const hour = 60 * minute;
const day = 24 * hour;
const at = (time: number): Date => new Date(written.getTime() + time);

const identity = new ServerIdentity(testKey("rescuemesh test organisation"));
const fire = "org_fire";
const water = "org_water";
const bole = "region_bole";
const arada = "region_arada";

interface Member {
  phone: TestPhone;
  session: Session;
}

const inArea = (regionId: unknown): Partial<MessageEnvelope> => ({
  audience: {
    type: "organisation",
    organisationId: fire,
    regionId: regionId as string,
  },
});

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

describe("synchronisation", () => {
  let file: SqliteFile;
  let accounts: AccountStore;
  let changes: ChangeStore;
  let sync: SyncService;
  let abeba: Member;
  let chief: Member;

  const serviceWith = (changes: ChangeStore): SyncService =>
    new SyncService(accounts, changes, identity, { isExercise: true });

  beforeEach(() => {
    file = new SqliteFile(":memory:");
    accounts = new AccountStore(file);
    changes = new ChangeStore(file);
    sync = serviceWith(changes);
    accounts.addOrganisation(fire, "Fire brigade", written);
    accounts.addOrganisation(water, "Water rescue", written);
    abeba = member("abeba", { [fire]: "volunteer" });
    chief = member("chief", { [fire]: "coordinator" });
  });
  afterEach(() => file.close());

  function member(
    name: string,
    roles: Record<string, Role> = {},
    phone = new TestPhone(`phone of ${name}`),
  ): Member {
    const accountId = `acc_${name}`;
    if (!accounts.account(accountId)) {
      const email = `${name}@example.org`;
      accounts.addAccount({ id: accountId, email, password: "" }, written);
    }
    for (const [organisationId, role] of Object.entries(roles)) {
      accounts.setMembership(accountId, organisationId, role, written);
    }
    const time = written.getTime();
    return {
      phone,
      session: {
        tokenHash: name,
        accountId,
        deviceId: phone.deviceId,
        createdAt: time,
        usedAt: time,
        passwordAt: time,
        challengeHash: null,
        challengeUntil: null,
      },
    };
  }

  const pushOf = (messages: TestMessage[], sentAt = at(0)): SyncPush => ({
    type: "sync.push.v1",
    pushId: `push_${randomBytes(16).toString("hex")}`,
    sentAt: sentAt.toISOString(),
    commands: messages.map((message) => ({
      commandId: message.envelope.messageId,
      message: compact(message),
    })),
  });

  /** One second after the phone sent it. */
  function push(
    { session }: Member,
    messages: TestMessage[],
    { sentAt = at(0), now = new Date(sentAt.getTime() + 1000) } = {},
  ): CommandResult[] {
    return sync.push(session, pushOf(messages, sentAt), now).answer.results;
  }

  function pull(
    { session }: Member,
    after?: string,
    organisation = fire,
    now = at(hour),
  ): SyncPullAnswer {
    const query = {
      type: "sync.pull.v1",
      organisation,
      ...(after !== undefined && { after }),
    };
    return sync.pull(session, query, now).answer;
  }

  /** What a coordinator would read about everybody. */
  function minutes(answer = pull(chief)): Record<string, unknown> {
    return Object.fromEntries(
      answer.changes.map((change) => [
        change.subject.replace("availability/acc_", ""),
        "message" in change ? contents.get(change.message) : null,
      ]),
    );
  }

  /** What the messages say that {@link can} made. */
  const contents = new Map<string, unknown>();

  function says(
    { phone, session }: Member,
    organisationId: string,
    availableMinutes: unknown,
    changes: Partial<MessageEnvelope> = {},
  ): TestMessage {
    return phone.availability(
      organisationId,
      session.accountId,
      availableMinutes,
      changes,
    );
  }

  function can(
    member: Member,
    availableMinutes: number,
    changes: Partial<MessageEnvelope> = {},
  ): TestMessage {
    const message = says(member, fire, availableMinutes, changes);
    contents.set(compact(message), availableMinutes);
    return message;
  }

  const accepted = (time: Date, message: TestMessage): CommandResult => ({
    commandId: message.envelope.messageId,
    outcome: "accepted",
    at: time.toISOString(),
  });

  it("answers exactly as the phones expect it", () => {
    const fixture = readFixture<{
      at: string;
      accountId: string;
      organisationId: string;
      regionId: string;
      feedId: string;
      push: SyncPush;
      pushAnswer: { answer: SyncPushAnswer };
      coordinatorId: string;
      pullAnswer: { answer: SyncPullAnswer };
    }>("synchronisation.v1.json");
    file.run(`UPDATE sync_feed SET feed_id = ?`, [fixture.feedId]);
    sync = serviceWith(new ChangeStore(file));
    const now = new Date(fixture.at);
    const phone = new TestPhone("rescuemesh test phone");
    const author = member(
      "fixture",
      { [fixture.organisationId]: "volunteer" },
      phone,
    );
    accounts.setRegions("acc_fixture", fixture.organisationId, [
      fixture.regionId,
    ]);
    const reader = member(
      "reader",
      { [fixture.organisationId]: "coordinator" },
      phone,
    );

    expect(fixture.accountId).toBe(author.session.accountId);
    expect(fixture.coordinatorId).toBe(reader.session.accountId);
    expect(sync.push(author.session, fixture.push, now)).toEqual(
      fixture.pushAnswer,
    );
    expect(
      sync.pull(
        reader.session,
        { type: "sync.pull.v1", organisation: fixture.organisationId },
        now,
      ),
    ).toEqual(fixture.pullAnswer);
  });

  describe("sending", () => {
    it("signs what it says, for this phone and this push", () => {
      const body = pushOf([can(abeba, 60)]);
      const { answer, signature } = sync.push(abeba.session, body, at(1000));

      expect(signerOf(answer, signature)).toBe(identity.deviceId);
      expect(answer).toMatchObject({
        type: "sync.push.answer.v1",
        pushId: body.pushId,
        deviceId: abeba.phone.deviceId,
        serverTime: at(1000).toISOString(),
      });
    });

    it("gives each command its own result, and takes the good ones", () => {
      const [first, last] = [can(abeba, 30), can(abeba, 60)];
      const unknown = says(abeba, fire, 1, {
        payloadType: "member.mood.changed.v1",
      });
      const late = says(abeba, fire, 2, {
        createdAt: at(-2 * hour).toISOString(),
        expiresAt: at(-hour).toISOString(),
      });
      const elsewhere = says(abeba, water, 3);
      const body = pushOf([first, unknown, late, elsewhere, last]);
      body.commands.splice(1, 0, {
        commandId: `msg_${"0".repeat(32)}`,
        message: "nonsense",
      });

      const { answer } = sync.push(abeba.session, body, at(1000));

      expect(answer.results.map(({ commandId }) => commandId)).toEqual(
        body.commands.map(({ commandId }) => commandId),
      );
      expect(
        answer.results.map((result) =>
          result.outcome === "accepted" ? "accepted" : result.reason,
        ),
      ).toEqual([
        "accepted",
        "notValid",
        "notKnown",
        "tooOld",
        "notAllowed",
        "accepted",
      ]);
      expect(minutes()).toEqual({ abeba: 60 });
    });

    it("takes a command once, however often it comes", () => {
      const command = can(abeba, 60);
      const first = push(abeba, [command], { now: at(1000) });
      const before = pull(chief);

      const again = push(abeba, [command], {
        sentAt: at(day),
        now: at(day + 1000),
      });

      expect(first).toEqual([accepted(at(1000), command)]);
      expect(again).toEqual(first);
      expect(pull(chief, before.cursor).changes).toEqual([]);
    });

    it("says that it took a command also when that was long ago", () => {
      const command = can(abeba, 60);
      const first = push(abeba, [command]);
      accounts.removeMembership(abeba.session.accountId, fire);

      const late = { sentAt: at(5 * day) };
      expect(push(abeba, [command], late)).toEqual(first);
      // But nothing new after that.
      expect(push(abeba, [can(abeba, 0)])).toMatchObject([
        { reason: "notAllowed" },
      ]);
    });

    it("forgets the numbers of commands after a month", () => {
      const command = can(abeba, 60);
      push(abeba, [command]);
      const days = (count: number): CommandResult[] =>
        push(abeba, [command, can(abeba, 1)], { sentAt: at(count * day) });

      expect(days(29)[0]).toMatchObject({ outcome: "accepted" });
      expect(days(31)[0]).toMatchObject({ reason: "tooOld" });
    });

    it("keeps the first content of a number", () => {
      const first = can(abeba, 60);
      const { messageId } = first.envelope;
      push(abeba, [first]);

      expect(push(abeba, [can(abeba, 0, { messageId })])).toEqual([
        { commandId: messageId, outcome: "refused", reason: "notValid" },
      ]);
      expect(minutes()).toEqual({ abeba: 60 });
    });

    it.each<[string, Partial<MessageEnvelope>, string]>([
      [
        "an incident",
        { audience: { type: "incident", incidentId: "inc_1" } },
        "notAllowed",
      ],
      [
        "one phone",
        { audience: { type: "device", deviceId: "dev_1" } },
        "notAllowed",
      ],
      [
        "some roles only",
        {
          audience: {
            type: "organisation",
            organisationId: fire,
            roles: ["x"],
          },
        },
        "notAllowed",
      ],
      [
        "an incident of the organisation",
        {
          audience: {
            type: "organisation",
            organisationId: fire,
            incidentId: "inc_1",
          },
        },
        "notAllowed",
      ],
      ["an area that is not theirs", inArea(bole), "notAllowed"],
      ["real use", { exercise: false }, "notAllowed"],
      ["other phones too", { hopLimit: 1 }, "notAllowed"],
      [
        "longer than three days",
        { expiresAt: at(messageLifetime + 1).toISOString() },
        "notAllowed",
      ],
      ["a responder", { trustLevel: 3 }, "notAllowed"],
      ["a guest", { trustLevel: 0 }, "notValid"],
      ["the public", { encryption: { mode: "none" } }, "notValid"],
    ])("refuses a command of a volunteer for %s", (_, changed, reason) => {
      expect(push(abeba, [can(abeba, 60, changed)])).toMatchObject([
        { outcome: "refused", reason },
      ]);
      expect(pull(chief).changes).toEqual([]);
    });

    it("refuses what somebody changed or wrote wrong", () => {
      const { envelope, payload } = can(abeba, 60);
      const other = can(abeba, 30);
      const wrong: TestMessage[] = [
        { envelope, payload: { ...(payload as object), availableMinutes: 61 } },
        { envelope: { ...envelope, priority: "low" }, payload },
        {
          envelope: { ...envelope, signature: other.envelope.signature },
          payload,
        },
      ];
      const nonsense = [-1, 7 * 24 * 60 + 1, "60", null].map((minutes) =>
        says(abeba, fire, minutes),
      );
      const more = abeba.phone.message(
        { ...other.envelope, messageId: `msg_${"1".repeat(32)}` },
        { ...(payload as object), place: "Meskel Square" },
      );

      for (const message of [...wrong, ...nonsense, more]) {
        expect(push(abeba, [message])).toMatchObject([{ reason: "notValid" }]);
      }
      const renamed = pushOf([can(abeba, 60)]);
      const [command] = renamed.commands;
      if (command) command.commandId = `msg_${"2".repeat(32)}`;
      expect(
        sync.push(abeba.session, renamed, at(0)).answer.results,
      ).toMatchObject([{ reason: "notValid" }]);
      expect(pull(chief).changes).toEqual([]);
    });

    it("takes only what the phone wrote that is signed in", () => {
      const tablet = member("abeba", {}, new TestPhone("tablet of abeba"));
      expect(push(tablet, [can(abeba, 60)])).toMatchObject([
        { reason: "notAllowed" },
      ]);
      expect(push(chief, [can(abeba, 60)])).toMatchObject([
        { reason: "notAllowed" },
      ]);
    });

    it("keeps two people apart who use the same phone", () => {
      const command = can(abeba, 60);
      const dawit = member("dawit", { [fire]: "volunteer" }, abeba.phone);

      // It waited on the phone when somebody else signed in there.
      expect(push(dawit, [command])).toMatchObject([{ reason: "notAllowed" }]);
      expect(push(dawit, [can(dawit, 30)])).toMatchObject([
        { outcome: "accepted" },
      ]);
      expect(minutes()).toEqual({ dawit: 30 });
    });

    it("looks at the role now, and at each organisation", () => {
      const inWater = says(abeba, water, 60);
      expect(push(abeba, [inWater])).toMatchObject([{ reason: "notAllowed" }]);

      member("abeba", { [fire]: "responder", [water]: "volunteer" });

      // The same command gets a new look.
      expect(push(abeba, [inWater])).toMatchObject([{ outcome: "accepted" }]);
      const asResponder = can(abeba, 60, { trustLevel: 3 });
      expect(push(abeba, [asResponder])).toMatchObject([
        { outcome: "accepted" },
      ]);
      const inWaterToo = says(abeba, water, 60, { trustLevel: 3 });
      expect(push(abeba, [inWaterToo])).toMatchObject([
        { reason: "notAllowed" },
      ]);
    });

    it.each([
      ["far behind", -4000 * day],
      ["ahead", 400 * day],
    ])("calculates with a clock that is %s", (_, wrong) => {
      const now = at(5 * hour);
      const command = can(abeba, 60);

      // Written three hours before it was sent, whatever the real time is.
      const real = new Date(now.getTime() + wrong);
      const results = push(abeba, [command], {
        sentAt: at(3 * hour),
        now: real,
      });

      expect(results).toEqual([accepted(real, command)]);
      expect(pull(chief).changes).toMatchObject([
        { writtenAt: new Date(real.getTime() - 3 * hour).toISOString() },
      ]);
    });

    it("never writes down a time in the future", () => {
      push(abeba, [can(abeba, 60)], { sentAt: at(-hour), now: at(0) });

      expect(pull(chief).changes).toMatchObject([
        { writtenAt: at(0).toISOString() },
      ]);
    });

    it("refuses what expired on the clock that wrote it", () => {
      const command = can(abeba, 60, { expiresAt: at(hour).toISOString() });
      const send = (after: number): CommandResult[] =>
        push(abeba, [command], { sentAt: at(after) });

      expect(send(hour)).toMatchObject([{ reason: "tooOld" }]);
      expect(send(hour - 1)).toMatchObject([{ outcome: "accepted" }]);
    });

    it("lets the latest one of a phone count, in whatever order", () => {
      const [first, second, third] = [1, 2, 3].map((n) => can(abeba, n));
      if (!first || !second || !third) throw new Error("There are three.");

      expect(push(abeba, [second])).toMatchObject([{ outcome: "accepted" }]);
      // It arrives later, with a clock that went on. It was written earlier.
      expect(push(abeba, [first])).toMatchObject([{ outcome: "accepted" }]);
      expect(minutes()).toEqual({ abeba: 2 });
      push(abeba, [third]);
      expect(minutes()).toEqual({ abeba: 3 });
    });

    it("compares the time between two phones of a person", () => {
      const tablet = member("abeba", {}, new TestPhone("tablet of abeba"));
      const onTablet = can(tablet, 10);

      push(abeba, [can(abeba, 20)], { sentAt: at(hour), now: at(hour) });
      // Written two hours before, and without internet until now.
      push(tablet, [onTablet], { sentAt: at(4 * hour), now: at(3 * hour) });
      expect(minutes()).toEqual({ abeba: 20 });

      push(tablet, [can(tablet, 30)], { sentAt: at(0), now: at(4 * hour) });
      expect(minutes()).toEqual({ abeba: 30 });
    });

    it("keeps nothing of a push when something breaks", () => {
      const commands = [can(abeba, 60), can(abeba, 30)];
      jest
        .spyOn(changes, "put")
        .mockImplementationOnce(changes.put.bind(changes))
        .mockImplementationOnce(() => {
          throw new Error("The disk is full.");
        });

      expect(() => push(abeba, commands)).toThrow("The disk is full.");
      jest.restoreAllMocks();
      expect(pull(chief).changes).toEqual([]);

      expect(push(abeba, commands, { now: at(9000) })).toEqual(
        commands.map((command) => accepted(at(9000), command)),
      );
      expect(minutes()).toEqual({ abeba: 30 });
    });

    it("knows its commands after a new start", () => {
      const command = can(abeba, 60);
      const first = push(abeba, [command]);
      const { cursor } = pull(chief);

      sync = serviceWith(new ChangeStore(file));

      expect(push(abeba, [command], { sentAt: at(hour) })).toEqual(first);
      expect(pull(chief, cursor)).toMatchObject({
        startsAgain: false,
        changes: [],
      });
    });

    it("says no to everything that is no push", () => {
      const good = pushOf([can(abeba, 60)]);
      const [command] = good.commands;
      const full = Array.from({ length: maxPushCommands + 1 }, () =>
        can(abeba, 1),
      );
      for (const body of [
        undefined,
        {},
        { ...good, more: 1 },
        { ...good, type: "sync.push.v2" },
        { ...good, pushId: "push_1" },
        { ...good, sentAt: "today" },
        { ...good, sentAt: "2026-08-05" },
        { ...good, commands: [] },
        { ...good, commands: [command, command] },
        { ...good, commands: [{ ...command, more: 1 }] },
        { ...good, commands: [{ ...command, commandId: "1" }] },
        pushOf(full),
      ]) {
        const send = (): unknown => sync.push(abeba.session, body, at(0));
        expect(reasonOf(send)).toBe("notValid");
      }
    });

    it("needs a phone that proved its key", () => {
      const session = { ...abeba.session, deviceId: null };
      const body = pushOf([can(abeba, 60)]);

      expect(reasonOf(() => sync.push(session, body))).toBe("notRegistered");
      expect(reasonOf(() => sync.pull(session, {}))).toBe("notRegistered");
    });

    it("stops a phone with a mistake, and no other one", () => {
      const send = (by: Member, count: number): string =>
        reasonOf(() =>
          push(
            by,
            Array.from({ length: count }, () => can(by, 1)),
          ),
        );
      for (let sent = 0; sent < UploadLimits.perMinute; sent += 20) {
        expect(send(abeba, 20)).toBe("none");
      }

      expect(send(abeba, 1)).toBe("busy");
      expect(send(chief, 1)).toBe("none");
      // It may still ask.
      expect(reasonOf(() => pull(abeba))).toBe("none");
    });
  });

  describe("areas", () => {
    let organisations: OrganisationsService;
    let boss: Member;
    beforeEach(() => {
      organisations = new OrganisationsService(accounts, changes);
      boss = member("boss", { [fire]: "administrator" });
    });

    const limit = ({ session }: Member, ...regionIds: string[]): void =>
      organisations.setRegions(
        boss.session,
        fire,
        session.accountId,
        { regionIds },
        written,
      );

    /** What everybody reads, as area or person and minutes. */
    const read = (by: Member, after?: string): Record<string, unknown> =>
      minutes(pull(by, after));

    it("takes a command only for an area of the person", () => {
      limit(abeba, bole, arada);

      const results = push(abeba, [
        can(abeba, 1, inArea(bole)),
        can(abeba, 2, inArea(arada)),
        can(abeba, 3, inArea("region_lideta")),
        can(abeba, 4),
        ...[null, [bole], ""].map((value) => can(abeba, 5, inArea(value))),
      ]);

      expect(results.map(({ outcome }) => outcome)).toEqual([
        "accepted",
        "accepted",
        ...Array.from({ length: 5 }, () => "refused"),
      ]);
      expect(read(chief)).toEqual({
        "abeba/region_bole": 1,
        "abeba/region_arada": 2,
      });
      expect(read(abeba)).toEqual(read(chief));
    });

    it("looks at the areas now", () => {
      const before = can(abeba, 60, inArea(bole));
      expect(push(abeba, [before])).toMatchObject([{ reason: "notAllowed" }]);

      limit(abeba, bole);
      // The same command gets a new look.
      expect(push(abeba, [before])).toMatchObject([{ outcome: "accepted" }]);

      limit(abeba, arada);
      expect(push(abeba, [can(abeba, 30, inArea(bole))])).toMatchObject([
        { reason: "notAllowed" },
      ]);
    });

    it("shows a coordinator their areas, and who helps everywhere", () => {
      const dawit = member("dawit", { [fire]: "responder" });
      const eden = member("eden", { [fire]: "volunteer" });
      limit(abeba, bole);
      limit(dawit, arada);
      push(abeba, [can(abeba, 1, inArea(bole))]);
      push(dawit, [can(dawit, 2, inArea(arada))]);
      push(eden, [can(eden, 3)]);
      const everybody = pull(chief);

      limit(chief, bole);

      const limited = pull(chief, everybody.cursor);
      expect(limited.startsAgain).toBe(true);
      expect(minutes(limited)).toEqual({ "abeba/region_bole": 1, eden: 3 });
      push(dawit, [can(dawit, 4, inArea(arada))]);
      expect(pull(chief, limited.cursor)).toMatchObject({
        startsAgain: false,
        changes: [],
      });
      limit(chief, bole, arada);
      expect(read(chief)).toHaveProperty(["dawit/region_arada"], 4);
      limit(chief);
      expect(read(chief)).toHaveProperty(["dawit/region_arada"], 4);
    });

    it("takes back what somebody said for an area that they lost", () => {
      push(abeba, [can(abeba, 1)]);
      limit(abeba, bole, arada);
      push(abeba, [can(abeba, 2, inArea(bole)), can(abeba, 3, inArea(arada))]);
      const before = pull(chief);
      expect(minutes(before)).toEqual({
        abeba: null,
        "abeba/region_bole": 2,
        "abeba/region_arada": 3,
      });

      limit(abeba, arada);
      expect(read(chief, before.cursor)).toEqual({ "abeba/region_bole": null });
      expect(read(abeba)).toMatchObject({ "abeba/region_bole": null });
      limit(abeba);
      expect(read(chief, before.cursor)).toEqual({
        "abeba/region_bole": null,
        "abeba/region_arada": null,
      });
    });

    it("leaves nothing of a person who was removed", () => {
      limit(abeba, bole, arada);
      push(abeba, [can(abeba, 2, inArea(bole)), can(abeba, 3, inArea(arada))]);

      organisations.remove(boss.session, fire, "acc_abeba", written);

      expect(read(chief)).toEqual({
        "abeba/region_bole": null,
        "abeba/region_arada": null,
      });
      // Who comes back is a new member.
      member("abeba", { [fire]: "volunteer" });
      expect(push(abeba, [can(abeba, 4)])).toMatchObject([
        { outcome: "accepted" },
      ]);
    });
  });

  describe("the audit list", () => {
    const commandLines = (): AuditEvent[] =>
      accounts
        .auditEvents()
        .filter(({ action }) => action.startsWith("command."));
    const lineOf = (
      message: TestMessage,
      changes: Partial<AuditEvent>,
    ): AuditEvent => ({
      at: at(1000).getTime(),
      action: "command.accepted",
      actorId: "acc_abeba",
      organisationId: fire,
      target: "member.availability.changed.v1",
      detail: null,
      deviceId: abeba.phone.deviceId,
      correlationId: message.envelope.messageId,
      ...changes,
    });

    it("has one line for an accepted command, without what it said", () => {
      const command = can(abeba, 4321);
      push(abeba, [command]);
      push(abeba, [command], { sentAt: at(hour) });

      expect(commandLines()).toEqual([lineOf(command, {})]);
      expect(JSON.stringify(commandLines())).not.toContain("4321");
    });

    it("says exactly why a command was refused", () => {
      const dawit = member("dawit", { [fire]: "volunteer" }, abeba.phone);
      const first = can(abeba, 1);
      push(abeba, [first]);
      accounts.setRegions("acc_abeba", fire, [bole]);
      const { messageId } = first.envelope;
      const mine = inArea(bole);
      const signature = can(abeba, 1).envelope.signature;
      const good = can(abeba, 1, mine);
      const broken: TestMessage = {
        ...good,
        envelope: { ...good.envelope, signature },
      };
      const nothing = { organisationId: null, target: "unknown" };
      const cases: [string, TestMessage, Partial<AuditEvent>][] = [
        [
          "notKnown",
          can(abeba, 1, { payloadType: "member.mood.changed.v1" }),
          nothing,
        ],
        ["notValid", broken, nothing],
        ["numberUsed", can(abeba, 2, { messageId, ...mine }), {}],
        ["otherPhone", can(chief, 1, mine), {}],
        ["otherPerson", can(dawit, 1, mine), {}],
        [
          "otherAudience",
          can(abeba, 1, {
            audience: { type: "incident", incidentId: "inc_1" },
          }),
          { organisationId: null },
        ],
        ["otherUse", can(abeba, 1, { exercise: false, ...mine }), {}],
        ["goesTooFar", can(abeba, 1, { hopLimit: 1, ...mine }), {}],
        [
          "goesTooFar",
          can(abeba, 1, {
            expiresAt: at(messageLifetime + 1).toISOString(),
            ...mine,
          }),
          {},
        ],
        [
          "tooOld",
          can(abeba, 1, {
            createdAt: at(-2 * hour).toISOString(),
            expiresAt: at(-hour).toISOString(),
            ...mine,
          }),
          {},
        ],
        ["notMember", says(abeba, water, 1), { organisationId: water }],
        // Nobody made this one.
        ["notMember", says(abeba, "org_none", 1), { organisationId: null }],
        ["roleTooLow", can(abeba, 1, { trustLevel: 3, ...mine }), {}],
        ["otherArea", can(abeba, 1, inArea(arada)), {}],
      ];
      const before = commandLines().length;

      const results = push(
        abeba,
        cases.map(([, message]) => message),
      );

      expect(commandLines().slice(before)).toEqual(
        cases.map(([detail, message, changes]) =>
          lineOf(message, { action: "command.refused", detail, ...changes }),
        ),
      );
      // The phone hears less.
      expect(
        results.map((result) => result.outcome === "refused" && result.reason),
      ).toEqual([
        "notKnown",
        ...["notValid", "notValid"],
        ...Array.from({ length: 6 }, () => "notAllowed"),
        "tooOld",
        ...Array.from({ length: 4 }, () => "notAllowed"),
      ]);
    });

    it("cannot be filled with nonsense", () => {
      const nonsense = (by: Member, now: number): CommandResult[] =>
        push(
          by,
          Array.from({ length: maxPushCommands }, () => says(by, water, 1)),
          { now: at(now) },
        );
      const countOf = ({ phone }: Member): number =>
        commandLines().filter(({ deviceId }) => deviceId === phone.deviceId)
          .length;
      const most = SyncService.mostRefusalsWritten;

      nonsense(abeba, 0);
      expect(nonsense(abeba, hour - 1)).toHaveLength(maxPushCommands);
      expect(countOf(abeba)).toBe(most);
      // The good ones are always there, and those of others too.
      push(abeba, [can(abeba, 1)], { now: at(hour - 1) });
      nonsense(chief, hour - 1);
      expect(countOf(abeba)).toBe(most + 1);
      expect(countOf(chief)).toBe(most);

      nonsense(abeba, hour);
      expect(countOf(abeba)).toBe(2 * most + 1);
    });

    it("has nothing of a push that was not kept", () => {
      jest.spyOn(changes, "put").mockImplementationOnce(() => {
        throw new Error("The disk is full.");
      });

      expect(() => push(abeba, [says(abeba, water, 1), can(abeba, 1)])).toThrow(
        "The disk is full.",
      );
      jest.restoreAllMocks();
      expect(commandLines()).toEqual([]);
    });

    it("has the line of every command that was kept", () => {
      jest.spyOn(accounts, "note").mockImplementationOnce(() => {
        throw new Error("The disk is full.");
      });

      expect(() => push(abeba, [can(abeba, 1)])).toThrow("The disk is full.");
      jest.restoreAllMocks();
      expect(pull(chief).changes).toEqual([]);
    });
  });

  describe("asking", () => {
    it("gives only what came after the cursor", () => {
      push(abeba, [can(abeba, 60)]);
      const first = pull(chief);
      const dawit = member("dawit", { [fire]: "responder" });
      push(dawit, [can(dawit, 90)]);

      const second = pull(chief, first.cursor);

      expect(first).toMatchObject({
        type: "sync.pull.answer.v1",
        deviceId: chief.phone.deviceId,
        organisationId: fire,
        after: null,
        serverTime: at(hour).toISOString(),
        startsAgain: true,
        hasMore: false,
      });
      expect(minutes(first)).toEqual({ abeba: 60 });
      expect(second).toMatchObject({
        after: first.cursor,
        startsAgain: false,
        hasMore: false,
      });
      expect(minutes(second)).toEqual({ dawit: 90 });
      expect(pull(chief, second.cursor)).toMatchObject({
        changes: [],
        cursor: second.cursor,
      });
    });

    it("signs the answer for this phone", () => {
      const query = { type: "sync.pull.v1", organisation: fire };
      const { answer, signature } = sync.pull(chief.session, query);

      expect(signerOf(answer, signature)).toBe(identity.deviceId);
    });

    it("gives the last word of each person, and who wrote it", () => {
      const first = [can(abeba, 1), can(abeba, 2)];
      const last = can(abeba, 3);
      push(abeba, [...first, last]);

      expect(pull(chief).changes).toEqual([
        {
          subject: "availability/acc_abeba",
          accountId: "acc_abeba",
          writtenAt: at(1000).toISOString(),
          message: compact(last),
        },
      ]);
    });

    it("shows others only to coordinators and administrators", () => {
      const dawit = member("dawit", { [fire]: "responder" });
      const boss = member("boss", { [fire]: "administrator" });
      push(abeba, [can(abeba, 60)]);
      push(dawit, [can(dawit, 90)]);

      expect(minutes(pull(abeba))).toEqual({ abeba: 60 });
      expect(minutes(pull(dawit))).toEqual({ dawit: 90 });
      const all = { abeba: 60, dawit: 90 };
      expect(minutes(pull(chief))).toEqual(all);
      expect(minutes(pull(boss))).toEqual(all);
      // Also on the other phone of the same person.
      const tablet = member("abeba", {}, new TestPhone("tablet of abeba"));
      expect(minutes(pull(tablet))).toEqual({ abeba: 60 });
    });

    it("keeps organisations apart", () => {
      member("abeba", { [water]: "volunteer" });
      const captain = member("captain", { [water]: "administrator" });
      push(abeba, [can(abeba, 60), says(abeba, water, 30)]);

      expect(pull(captain, undefined, water).changes).toHaveLength(1);
      expect(pull(chief).changes).toHaveLength(1);
      expect(reasonOf(() => pull(captain))).toBe("notAllowed");
      expect(reasonOf(() => pull(chief, undefined, water))).toBe("notAllowed");
      expect(reasonOf(() => pull(chief, undefined, "org_x"))).toBe(
        "notAllowed",
      );
    });

    it("starts again when the cursor does not fit any more", () => {
      push(abeba, [can(abeba, 60)]);
      const { cursor } = pull(chief);
      const own = pull(abeba).cursor;
      const startsAgain = (by: Member, after: string): boolean => {
        const answer = pull(by, after);
        // It is no error, and the next cursor fits.
        expect(pull(by, answer.cursor).startsAgain).toBe(false);
        return answer.startsAgain;
      };

      expect(startsAgain(chief, cursor)).toBe(false);
      expect(startsAgain(chief, own)).toBe(true);
      expect(startsAgain(chief, "")).toBe(true);
      expect(startsAgain(chief, "nonsense")).toBe(true);
      expect(startsAgain(chief, `${cursor}9`)).toBe(true);

      member("chief", { [fire]: "administrator" });
      expect(startsAgain(chief, cursor)).toBe(true);
    });

    it("shows more after a better role, and less after a lower one", () => {
      push(abeba, [can(abeba, 60)]);
      push(chief, [can(chief, 90)]);
      const before = pull(abeba);

      member("abeba", { [fire]: "coordinator" });
      const after = pull(abeba, before.cursor);

      expect(after.startsAgain).toBe(true);
      expect(minutes(after)).toEqual({ abeba: 60, chief: 90 });
      member("abeba", { [fire]: "volunteer" });
      const again = pull(abeba, after.cursor);
      expect(again.startsAgain).toBe(true);
      expect(minutes(again)).toEqual({ abeba: 60 });
    });

    it("starts again after the server lost its data", () => {
      push(abeba, [can(abeba, 60)]);
      const { cursor } = pull(chief);
      file.run(`DELETE FROM sync_feed`);
      sync = serviceWith(new ChangeStore(file));

      expect(pull(chief, cursor)).toMatchObject({ startsAgain: true });
      expect(minutes()).toEqual({ abeba: 60 });
    });

    it("gives much in pages, and misses nothing in between", () => {
      const count = 2 * maxPullChanges + 30;
      const people = Array.from({ length: count }, (_, index) =>
        member(`p${index}`, { [fire]: "volunteer" }),
      );
      for (const person of people) push(person, [can(person, 1)]);

      const known: Record<string, unknown> = {};
      const sizes: number[] = [];
      let cursor: string | undefined;
      for (let hasMore = true; hasMore;) {
        const page = pull(chief, cursor);
        expect(page.startsAgain).toBe(cursor === undefined);
        sizes.push(page.changes.length);
        Object.assign(known, minutes(page));
        ({ cursor, hasMore } = page);
        if (sizes.length > 1) continue;
        // One that was read already, and one that comes later.
        for (const person of [people[0], people[count - 1]]) {
          if (person) push(person, [can(person, 2)]);
        }
      }

      expect(sizes).toEqual([maxPullChanges, maxPullChanges, 31]);
      expect(Object.keys(known)).toHaveLength(count);
      expect(known).toMatchObject({ p0: 2, p1: 1, [`p${count - 1}`]: 2 });
      expect(pull(chief, cursor).changes).toEqual([]);
    });

    it("never makes an answer larger than a phone reads", () => {
      const largest = Buffer.alloc(maxTextEnvelopeBytes).toString("base64url");
      for (let index = 0; index < 20; index++) {
        changes.put(fire, {
          subject: `large/${index}`,
          accountId: "acc_abeba",
          readerId: null,
          regionId: null,
          incidentId: null,
          endedAt: null,
          message: largest,
          writtenAt: 0,
        });
      }

      const query = { type: "sync.pull.v1", organisation: fire };
      const first = sync.pull(chief.session, query);

      expect(JSON.stringify(first).length).toBeLessThan(256 * 1024);
      expect(JSON.stringify(first).length).toBeGreaterThan(maxPullSize);
      const sizes: number[] = [];
      let page = first.answer;
      for (; page.hasMore; page = pull(chief, page.cursor)) {
        sizes.push(page.changes.length);
      }
      expect([...sizes, page.changes.length]).toEqual([8, 8, 4]);
    });

    it("says that nothing is left of a person who was removed", () => {
      const organisations = new OrganisationsService(accounts, changes);
      const boss = member("boss", { [fire]: "administrator" });
      const quiet = member("quiet", { [fire]: "volunteer" });
      push(abeba, [can(abeba, 60)]);
      const { cursor } = pull(chief);
      const own = pull(abeba).cursor;

      for (const { session } of [abeba, quiet]) {
        organisations.remove(boss.session, fire, session.accountId, written);
      }

      const after = pull(chief, cursor);
      expect(after.changes).toEqual([
        { subject: "availability/acc_abeba", removed: true },
      ]);
      expect(reasonOf(() => pull(abeba))).toBe("notAllowed");
      expect(reasonOf(() => pull(abeba, own))).toBe("notAllowed");
      // And it begins anew when the person comes back.
      member("abeba", { [fire]: "volunteer" });
      push(abeba, [can(abeba, 30)], { sentAt: at(0), now: at(-hour) });
      expect(minutes(pull(chief, after.cursor))).toEqual({ abeba: 30 });
    });

    describe("assignments", () => {
      const dawit = (): Member => member("dawit", { [fire]: "responder" });
      const ask = (
        by: Member,
        to: unknown,
        content: Record<string, unknown> = {},
        changes: Partial<MessageEnvelope> = {},
      ): TestMessage =>
        by.phone.assignment(fire, by.session.accountId, to, content, changes);
      const subject = `assignment/task_${"1".repeat(32)}/acc_dawit`;
      const subjects = (by: Member, after?: string): string[] =>
        pull(by, after).changes.map((change) =>
          "removed" in change ? `-${change.subject}` : change.subject,
        );
      const refusals = (): (string | null)[] =>
        accounts
          .auditEvents()
          .flatMap(({ action, detail }) =>
            action === "command.refused" ? [detail] : [],
          );

      it("reach the person, those who lead, and nobody else", () => {
        const [reader, other] = [
          dawit(),
          member("sara", { [fire]: "responder" }),
        ];
        expect(push(chief, [ask(chief, "acc_dawit")])).toMatchObject([
          { outcome: "accepted" },
        ]);

        expect(subjects(reader)).toEqual([subject]);
        expect(subjects(chief)).toEqual([subject]);
        expect(subjects(other)).toEqual([]);
        expect(subjects(abeba)).toEqual([]);
        expect(pull(reader).changes).toMatchObject([
          { accountId: "acc_chief" },
        ]);
      });

      it("can be changed by everybody who leads", () => {
        const reader = dawit();
        const boss = member("boss", { [fire]: "administrator" });
        push(chief, [ask(chief, "acc_dawit")]);
        const { cursor } = pull(reader);
        const over = ask(boss, "acc_dawit", { isOpen: false });
        push(boss, [over], { sentAt: at(minute) });

        expect(pull(reader, cursor).changes).toMatchObject([
          { subject, accountId: "acc_boss", message: compact(over) },
        ]);
      });

      it("come only from those who lead, whatever their phone says", () => {
        const reader = dawit();
        for (const by of [reader, abeba]) {
          expect(push(by, [ask(by, "acc_dawit")])).toMatchObject([
            { reason: "notAllowed" },
          ]);
        }
        expect(
          push(chief, [ask(chief, "acc_dawit", {}, { trustLevel: 2 })]),
        ).toMatchObject([{ reason: "notValid" }]);
        expect(refusals()).toEqual(["roleTooLow", "roleTooLow", "notValid"]);
        expect(subjects(reader)).toEqual([]);
      });

      it("go only to somebody who may read them", () => {
        dawit();
        accounts.setRegions("acc_dawit", fire, [bole]);
        const area = member("leader", { [fire]: "coordinator" });
        accounts.setRegions("acc_leader", fire, [arada, bole]);

        const outcomes = push(area, [
          ask(area, "acc_nobody", {}, inArea(bole)),
          ask(area, "acc_dawit", {}, inArea(arada)),
          ask(area, "acc_dawit", {}, inArea(bole)),
        ]).map(({ outcome }) => outcome);

        expect(outcomes).toEqual(["refused", "refused", "accepted"]);
        expect(refusals()).toEqual(["readerNotMember", "readerOtherArea"]);
        // For the whole organisation is for everybody in it.
        expect(push(chief, [ask(chief, "acc_dawit")])).toMatchObject([
          { outcome: "accepted" },
        ]);
      });

      it("go away with the person, and with the area", () => {
        const organisations = new OrganisationsService(accounts, changes);
        const boss = member("boss", { [fire]: "administrator" });
        const reader = dawit();
        const leads = (regionId: string): Member => {
          const leader = member(`leads_${regionId}`, { [fire]: "coordinator" });
          accounts.setRegions(leader.session.accountId, fire, [regionId]);
          return leader;
        };
        for (const regionId of [bole, arada]) {
          const leader = leads(regionId);
          push(leader, [ask(leader, "acc_dawit", {}, inArea(regionId))]);
        }
        const sara = member("sara", { [fire]: "responder" });
        push(chief, [ask(chief, "acc_dawit"), ask(chief, "acc_sara")]);
        expect(subjects(reader)).toHaveLength(3);
        const ofSara = subjects(sara);
        expect(ofSara).toHaveLength(1);
        const { cursor } = pull(chief);

        const setAreas = (regionIds: string[]): void =>
          organisations.setRegions(
            boss.session,
            fire,
            "acc_dawit",
            { regionIds },
            written,
          );
        setAreas([bole]);
        expect(subjects(reader).sort()).toEqual([
          subject,
          `${subject}/${bole}`,
        ]);
        expect(subjects(chief, cursor)).toEqual([`-${subject}/${arada}`]);
        setAreas([]);
        expect(
          subjects(reader).filter((it) => !it.startsWith("-")),
        ).toHaveLength(2);

        organisations.remove(boss.session, fire, "acc_dawit", written);
        expect(subjects(chief).filter((it) => !it.startsWith("-"))).toEqual(
          ofSara,
        );
        expect(subjects(sara)).toEqual(ofSara);
      });

      it("have to say what, where, and for whom", () => {
        dawit();
        for (const content of [
          { assigneeId: 1 },
          { assignmentId: "task_1" },
          { isOpen: 1 },
          { title: " " },
          { title: "a".repeat(121) },
          { title: "Turned \u202e round" },
          { place: "" },
          { incidentId: "inc_1" },
          { more: 1 },
        ]) {
          expect(push(chief, [ask(chief, "acc_dawit", content)])).toMatchObject(
            [{ reason: "notValid" }],
          );
        }
        const about = { incidentId: `inc_${"0".repeat(32)}` };
        expect(push(chief, [ask(chief, "acc_dawit", about)])).toMatchObject([
          { outcome: "accepted" },
        ]);
      });

      it("fit into a storage of the version before them", () => {
        push(abeba, [can(abeba, 60)]);
        file.run(`DROP INDEX sync_changes_by_reader`);
        for (const column of ["reader_id", "incident_id", "ended_at"]) {
          file.run(`ALTER TABLE sync_changes DROP COLUMN ${column}`);
        }
        changes = new ChangeStore(file);
        sync = serviceWith(changes);

        push(chief, [ask(chief, dawit().session.accountId)]);

        expect(subjects(chief)).toEqual(["availability/acc_abeba", subject]);
        expect(() => new ChangeStore(file)).not.toThrow();
      });
    });

    describe("changes about an emergency", () => {
      const incidentId = `inc_${"5".repeat(32)}`;
      const regionOf = (regionId?: string): Partial<MessageEnvelope> =>
        regionId === undefined ? {} : inArea(regionId);
      const say = (
        by: Member,
        content: Record<string, unknown> = {},
        changes: Partial<MessageEnvelope> = {},
      ): TestMessage =>
        by.phone.incidentChange(
          fire,
          {
            accountId: by.session.accountId,
            incidentId,
            changes: { peopleAffected: { value: 5, seen: [] } },
            ...content,
          },
          changes,
        );
      /** An assignment for the emergency. Each person has an own one. */
      const give = (
        to: Member,
        { by = chief, isOpen = true, about = incidentId, regionId = "" } = {},
      ): TestMessage =>
        by.phone.assignment(
          fire,
          by.session.accountId,
          to.session.accountId,
          { isOpen, incidentId: about },
          regionId ? inArea(regionId) : {},
        );
      const subjectOf = (
        { envelope }: TestMessage,
        regionId?: string,
      ): string =>
        ["incident", incidentId, envelope.messageId, regionId]
          .filter((part) => part !== undefined)
          .join("/");
      const said = (by: Member, after?: string): string[] =>
        pull(by, after).changes.flatMap(({ subject }) =>
          subject.startsWith("incident/") ? [subject] : [],
        );
      const leader = (name: string, regionIds: string[]): Member => {
        const it = member(name, { [fire]: "coordinator" });
        accounts.setRegions(it.session.accountId, fire, regionIds);
        return it;
      };
      const refusals = (): (string | null)[] =>
        accounts
          .auditEvents()
          .flatMap(({ action, detail }) =>
            action === "command.refused" ? [detail] : [],
          );
      const yes = [{ outcome: "accepted" }];
      const no = [{ reason: "notAllowed" }];

      it("count from now when the clock was wrong by years", () => {
        const time = (
          at: string,
          lasts = 72 * hour,
        ): Partial<MessageEnvelope> => ({
          createdAt: at,
          expiresAt: new Date(Date.parse(at) + lasts).toISOString(),
        });
        const wrong = "1970-01-01T00:12:00.000Z";
        const now = at(5 * hour);
        const send = (by: Member, message: TestMessage): CommandResult[] =>
          push(by, [message], { sentAt: now, now });
        push(chief, [give(abeba)]);
        const note = say(abeba, {}, time(wrong));
        expect(send(abeba, note)).toMatchObject(yes);
        expect(pull(chief).changes.at(-1)).toMatchObject({
          subject: subjectOf(note),
          writtenAt: now.toISOString(),
        });
        // Nobody knows whether it was written before.
        push(chief, [give(abeba, { isOpen: false })], { now: at(hour) });
        expect(send(abeba, say(abeba, {}, time(wrong)))).toMatchObject(no);

        // While the clock is still wrong, it counts the hours as always.
        const later = new Date("1970-01-01T03:12:00.000Z");
        const early = can(abeba, 60, time(wrong));
        expect(push(abeba, [early], { sentAt: later, now })).toMatchObject(yes);
        expect(pull(chief).changes.at(-1)).toMatchObject({
          writtenAt: new Date(now.getTime() - 3 * hour).toISOString(),
        });

        // How long somebody can help depends on when they said it.
        const old = [{ reason: "tooOld" }];
        expect(send(abeba, can(abeba, 60, time(wrong)))).toMatchObject(old);
        const first = time("2026-01-01T00:00:00.000Z");
        expect(send(chief, say(chief, {}, first))).toMatchObject(old);
      });

      it("all stay, and take no place of each other", () => {
        push(chief, [give(abeba)]);
        const all = [say(abeba), say(chief), say(abeba)];
        expect(push(abeba, [all[0]!, all[2]!])).toHaveLength(2);
        expect(push(chief, [all[1]!])).toMatchObject(yes);

        expect(said(chief).sort()).toEqual(
          all.map((message) => subjectOf(message)).sort(),
        );
        // Also when the phone did not hear the answer.
        expect(push(abeba, [all[0]!])).toMatchObject(yes);
        expect(said(chief)).toHaveLength(3);
      });

      it("come from those who lead, and from those who work on it", () => {
        const sara = member("sara", { [fire]: "responder" });
        expect(push(abeba, [say(abeba)])).toMatchObject(no);
        push(chief, [
          give(abeba),
          give(sara, { about: `inc_${"6".repeat(32)}` }),
        ]);

        expect(push(abeba, [say(abeba)])).toMatchObject(yes);
        expect(push(chief, [say(chief)])).toMatchObject(yes);
        // Another emergency gives no right about this one.
        expect(push(sara, [say(sara)])).toMatchObject(no);
        expect(refusals()).toEqual(["notTheirWork", "notTheirWork"]);
      });

      it("are for everybody who works on it, and nobody else", () => {
        const sara = member("sara", { [fire]: "responder" });
        const dawit = member("dawit", { [fire]: "responder" });
        push(chief, [give(abeba), give(dawit)]);
        const messages = [say(abeba), say(dawit)];
        push(abeba, [messages[0]!]);
        push(dawit, [messages[1]!]);

        const both = messages.map((message) => subjectOf(message));
        for (const by of [abeba, dawit, chief]) expect(said(by)).toEqual(both);
        expect(said(sara)).toEqual([]);
        // Nobody sees the assignment of somebody else.
        expect(
          pull(abeba).changes.filter(({ subject }) =>
            subject.startsWith("assignment/"),
          ),
        ).toHaveLength(1);
      });

      it("come from the beginning when somebody begins to work on it", () => {
        const sara = member("sara", { [fire]: "responder" });
        push(chief, [give(abeba)]);
        const before = say(abeba);
        push(abeba, [before]);
        const { cursor } = pull(sara);
        expect(pull(sara, cursor).startsAgain).toBe(false);

        push(chief, [give(sara)]);

        const now = pull(sara, cursor);
        expect(now.startsAgain).toBe(true);
        expect(said(sara, cursor)).toEqual([subjectOf(before)]);
        expect(pull(sara, now.cursor)).toMatchObject({
          startsAgain: false,
          changes: [],
        });
      });

      it("go away with the assignment, except the own ones", () => {
        const dawit = member("dawit", { [fire]: "responder" });
        push(chief, [give(abeba), give(dawit)]);
        const own = say(abeba);
        push(abeba, [own]);
        push(dawit, [say(dawit)]);
        const { cursor } = pull(abeba);

        push(chief, [give(abeba, { isOpen: false })], { sentAt: at(minute) });

        expect(pull(abeba, cursor).startsAgain).toBe(true);
        expect(said(abeba)).toEqual([subjectOf(own)]);
        expect(said(dawit)).toHaveLength(2);
      });

      it("still count when they were written in time", () => {
        push(chief, [give(abeba)]);
        // It ends at the minute 10.
        const end = give(abeba, { isOpen: false });
        push(chief, [end], { sentAt: at(10 * minute), now: at(20 * minute) });

        // Written 10 minutes before the phone had internet, so before the end.
        expect(
          push(abeba, [say(abeba)], {
            sentAt: at(11 * minute),
            now: at(20 * minute),
          }),
        ).toMatchObject(yes);
        expect(
          push(abeba, [say(abeba)], {
            sentAt: at(9 * minute),
            now: at(20 * minute),
          }),
        ).toMatchObject(no);
      });

      it("need an assignment that stays with its emergency", () => {
        const { accountId } = abeba.session;
        const task = (content: object, id: string): TestMessage =>
          chief.phone.assignment(fire, chief.session.accountId, accountId, {
            assignmentId: `task_${id.repeat(32)}`,
            ...content,
          });
        expect(push(chief, [task({ incidentId }, "1")])).toMatchObject(yes);

        for (const content of [
          { isOpen: false },
          { incidentId: `inc_${"6".repeat(32)}` },
        ]) {
          expect(push(chief, [task(content, "1")])).toMatchObject([
            { reason: "notValid" },
          ]);
        }
        expect(refusals()).toEqual(["otherIncident", "otherIncident"]);
        expect(push(abeba, [say(abeba)])).toMatchObject(yes);

        // It can begin without one.
        expect(push(chief, [task({}, "2")])).toMatchObject(yes);
        expect(push(chief, [task({ incidentId }, "2")])).toMatchObject(yes);
      });

      it("decide something only from those who lead", () => {
        push(chief, [give(abeba)]);
        const decision = { isDecision: true };

        expect(push(abeba, [say(abeba, decision)])).toMatchObject(no);
        expect(refusals()).toEqual(["roleTooLow"]);
        expect(push(chief, [say(chief, decision)])).toMatchObject(yes);
      });

      it("stay when the person leaves", () => {
        const organisations = new OrganisationsService(accounts, changes);
        const boss = member("boss", { [fire]: "administrator" });
        push(chief, [give(abeba)]);
        push(abeba, [say(abeba)]);

        organisations.remove(boss.session, fire, "acc_abeba", written);

        expect(said(chief)).toHaveLength(1);
        expect(push(abeba, [say(abeba)])).toMatchObject(no);

        // Who comes back needs a new assignment.
        push(chief, [say(chief)]);
        member("abeba", { [fire]: "responder" });
        expect(said(abeba)).toHaveLength(1);
        expect(push(abeba, [say(abeba)])).toMatchObject(no);
        expect(refusals()).toEqual(["notMember", "notTheirWork"]);
      });

      it("belong to the area of the emergency, whoever writes them", () => {
        const [here, there] = [
          leader("here", [bole]),
          leader("there", [arada]),
        ];
        const sara = member("sara", { [fire]: "responder" });
        accounts.setRegions("acc_sara", fire, [arada]);
        // The first one decides the area.
        const first = say(here, {}, inArea(bole));
        expect(push(here, [first])).toMatchObject(yes);
        // Somebody for everywhere can send anybody there.
        expect(push(chief, [give(sara)])).toMatchObject(yes);
        const more = [say(chief), say(sara, {}, inArea(arada))];
        expect(push(chief, [more[0]!])).toMatchObject(yes);
        expect(push(sara, [more[1]!])).toMatchObject(yes);

        const all = [first, ...more].map((it) => subjectOf(it, bole));
        for (const by of [here, chief, sara]) expect(said(by)).toEqual(all);
        expect(said(there)).toEqual([]);
        // Who leads another area has nothing to do with it.
        expect(push(there, [say(there, {}, inArea(arada))])).toMatchObject(no);
        expect(
          push(there, [give(sara, { by: there, regionId: arada })]),
        ).toMatchObject(no);
        expect(refusals()).toEqual(["otherArea", "otherArea"]);
      });

      it("are for every area when somebody for everywhere began", () => {
        const here = leader("here", [bole, arada]);
        push(chief, [give(abeba)]);
        const messages = [say(chief), say(here, {}, inArea(bole))];
        expect(push(chief, [messages[0]!])).toMatchObject(yes);
        expect(push(here, [messages[1]!])).toMatchObject(yes);

        const all = messages.map((message) => subjectOf(message));
        for (const by of [abeba, here, chief]) expect(said(by)).toEqual(all);
      });

      it("get their area also from an assignment", () => {
        const here = leader("here", [bole]);
        const there = leader("there", [arada]);
        push(here, [give(abeba, { by: here, regionId: bole })]);

        expect(push(there, [say(there, {}, inArea(arada))])).toMatchObject(no);
        const message = say(abeba);
        expect(push(abeba, [message])).toMatchObject(yes);
        expect(said(here)).toEqual([subjectOf(message, bole)]);
      });

      it("do not pass from one organisation to another", () => {
        const other = member("other", { [water]: "coordinator" });
        push(chief, [say(chief)]);

        const sameIncident = other.phone.incidentChange(water, {
          accountId: "acc_other",
          incidentId,
          changes: {},
          note: "Ours",
        });
        expect(push(other, [sameIncident])).toMatchObject(yes);
        expect(pull(other, undefined, water).changes).toHaveLength(1);
        expect(said(chief)).toHaveLength(1);
      });

      it("never get the number of another one", () => {
        push(chief, [give(abeba)]);
        const message = say(abeba);
        push(abeba, [message]);
        const { messageId } = message.envelope;

        expect(
          push(chief, [say(chief, {}, { messageId, ...regionOf() })]),
        ).toMatchObject([{ reason: "notValid" }]);
        expect(refusals()).toEqual(["numberUsed"]);
        expect(pull(chief).changes).toContainEqual(
          expect.objectContaining({
            accountId: "acc_abeba",
            message: compact(message),
          }),
        );
      });

      it("never say in the audit list what they said", () => {
        push(chief, [say(chief, { note: "Somebody is hurt" })]);
        const lines = JSON.stringify(accounts.auditEvents());
        expect(lines).toContain("incident.changed.v1");
        expect(lines).not.toContain("hurt");
        expect(lines).not.toContain(incidentId);
      });
    });

    it("says no to everything that is no question", () => {
      const good = { type: "sync.pull.v1", organisation: fire };
      for (const query of [
        undefined,
        {},
        { ...good, type: "sync.pull.v2" },
        { ...good, organisation: [fire] },
        { ...good, organisation: "fire" },
        { ...good, after: ["a", "b"] },
        { ...good, after: "a".repeat(129) },
        { ...good, more: "1" },
      ]) {
        expect(reasonOf(() => sync.pull(chief.session, query))).toBe(
          "notValid",
        );
      }
    });

    it("stops a phone that asks all the time", () => {
      for (let asked = 0; asked < UploadLimits.perMinute; asked++) pull(chief);

      expect(reasonOf(() => pull(chief))).toBe("busy");
      expect(reasonOf(() => push(chief, [can(chief, 1)]))).toBe("none");
    });
  });
});
