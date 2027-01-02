import { AccountStore } from "../src/accounts/account-store";
import {
  MessageEnvelope,
  decodeCompact,
  hasValidSignature,
  signerOf,
  validateMessageEnvelope,
} from "../src/protocol/message-envelope";
import {
  alertWords,
  PublicRecordsAnswer,
  recordKinds,
  recordsPullType,
  SignedPublicRecords,
} from "../src/protocol/public-records";
import { maxPullChanges } from "../src/protocol/sync-exchange";
import { PublicRecordStore } from "../src/public-records/public-record-store";
import {
  Publication,
  PublicRecords,
} from "../src/public-records/public-records.service";
import { ServerIdentity } from "../src/server-identity/server-identity";
import { SqliteFile } from "../src/storage/sqlite-file";
import { ChangeStore } from "../src/sync/change-store";
import { compact, readFixture, testKey } from "./support/test-phone";

interface Fixture {
  at: string;
  feedId: string;

  /** What the fields of an alert may say, for both sides. */
  alertWords: Record<string, string[]>;
  serverKeyLabel: string;
  secondServerKeyLabel: string;

  /** What everybody may see on the map, and what nobody may publish. */
  places: Record<"good" | "bad", Record<string, unknown>[]>;
  records: {
    subject: string;
    payload: Record<string, unknown>;
    envelope: MessageEnvelope;
  }[];
  answer: SignedPublicRecords;
  serverKeys: { payload: unknown; envelope: MessageEnvelope };
  answerOfSecond: SignedPublicRecords;
}

const fixture = readFixture<Fixture>("public-records.v1.json");
const now = new Date(fixture.at);
const day = 24 * 60 * 60 * 1000;
const later = (days: number): Date => new Date(now.getTime() + days * day);

/** The content of the example for one kind. */
function example(payloadType: string): Record<string, unknown> {
  const found = fixture.records.find(
    ({ envelope }) => envelope.payloadType === payloadType,
  );
  if (!found) throw new Error(payloadType);
  return found.payload;
}

const alert = "public.alert.issued.v1";
const numbers = "emergency.numbers.published.v1";
const settings = "service.settings.published.v1";
const keys = "server.keys.published.v1";
const download = "download.published.v1";
const dropPoint = "courier.drop-point.published.v1";
const place = "place.published.v1";

describe("public records", () => {
  let file: SqliteFile;
  let store: PublicRecordStore;
  let accounts: AccountStore;
  let records: PublicRecords;

  const serviceOf = (label: string, isExercise = true): PublicRecords =>
    new PublicRecords(
      store,
      accounts,
      new ChangeStore(file),
      new ServerIdentity(testKey(label)),
      { isExercise },
    );

  beforeEach(() => {
    file = new SqliteFile(":memory:");
    store = new PublicRecordStore(file);
    accounts = new AccountStore(file);
    records = serviceOf(fixture.serverKeyLabel);
  });
  afterEach(() => file.close());

  const ask = (after?: string, at = now): PublicRecordsAnswer =>
    records.page({ type: recordsPullType, ...(after && { after }) }, at).answer;

  const warning = (
    alertId = "alert_bole_rain",
    changes: Record<string, unknown> = {},
  ): Publication => ({
    payloadType: alert,
    payload: { ...example(alert), alertId, ...changes },
    expiresAt: later(1).toISOString(),
  });

  const subjects = ({ changes }: PublicRecordsAnswer): string[] =>
    changes.map((change) =>
      "removed" in change ? `-${change.subject}` : change.subject,
    );

  it("answers exactly as the phones expect it", () => {
    new ChangeStore(file);
    file.run(`UPDATE sync_feed SET feed_id = ?`, [fixture.feedId]);
    for (const { subject, payload, envelope } of fixture.records) {
      const kind = recordKinds.get(envelope.payloadType);
      expect(kind?.isContent(payload)).toBe(true);
      expect(kind?.subjectOf(payload)).toBe(subject);
      expect(validateMessageEnvelope(envelope)).toEqual([]);
      store.put({
        subject,
        message: compact({ envelope, payload }),
        endsAt: Date.parse(envelope.expiresAt),
      });
    }
    const mistake = { subject: "alert/alert_mistake", endsAt: later(1) };
    store.put({ ...mistake, message: null, endsAt: mistake.endsAt.getTime() });
    records = serviceOf(fixture.serverKeyLabel);
    const question = { type: recordsPullType };

    expect(records.page(question, now)).toEqual(fixture.answer);

    store.put({
      subject: "server/keys",
      message: compact(fixture.serverKeys),
      endsAt: later(1).getTime(),
    });
    expect(serviceOf(fixture.secondServerKeyLabel).page(question, now)).toEqual(
      fixture.answerOfSecond,
    );
  });

  it("lets an alert say what the phones understand", () => {
    expect(alertWords).toEqual(fixture.alertWords);
    for (const [field, words] of Object.entries(alertWords)) {
      for (const word of words) {
        expect(() =>
          records.publish(warning(undefined, { [field]: word }), now),
        ).not.toThrow();
      }
    }
  });

  it("signs every record, so that a phone can check it by itself", () => {
    records.publish(warning(), now);
    records.publish({ payloadType: settings, payload: {} }, now);
    records.tellRevoked("dev_0123456789abcdef01234567", now);

    const page = records.page({ type: recordsPullType }, now);

    const server = new ServerIdentity(testKey(fixture.serverKeyLabel));
    expect(signerOf(page.answer, page.signature)).toBe(server.deviceId);
    const messages = page.answer.changes.map((change) => {
      if ("removed" in change) throw new Error("It is there.");
      const message = decodeCompact(Buffer.from(change.message, "base64url"));
      const envelope = message.envelope as MessageEnvelope;
      expect(validateMessageEnvelope(envelope)).toEqual([]);
      expect(hasValidSignature(envelope)).toBe(true);
      return envelope;
    });
    expect(messages).toMatchObject([
      {
        logicalClock: { nodeId: server.deviceId, counter: 1 },
        priority: "critical",
        trustLevel: 4,
        exercise: true,
        audience: { type: "public", regionId: "region_addis_bole" },
        hopLimit: 7,
        createdAt: now.toISOString(),
        expiresAt: later(1).toISOString(),
        encryption: { mode: "none" },
      },
      {
        logicalClock: { counter: 2 },
        priority: "low",
        audience: { type: "public" },
        hopLimit: 0,
        expiresAt: later(3650).toISOString(),
      },
      { logicalClock: { counter: 3 }, priority: "urgent", hopLimit: 7 },
    ]);
  });

  it("marks what comes from a server for real use", () => {
    records = serviceOf(fixture.serverKeyLabel, false);
    records.publish(warning(), now);

    const [change] = ask().changes;
    if (!change || "removed" in change) throw new Error("It is there.");
    const { envelope } = decodeCompact(
      Buffer.from(change.message, "base64url"),
    );
    expect(envelope).toMatchObject({ exercise: false });
  });

  it("gives only what is new, and only the latest about each subject", () => {
    records.publish(warning(), now);
    const first = ask();
    expect(first).toMatchObject({ startsAgain: true, hasMore: false });
    expect(ask(first.cursor)).toMatchObject({
      after: first.cursor,
      startsAgain: false,
      changes: [],
      cursor: first.cursor,
    });

    records.publish(warning("alert_fire"), now);
    records.publish(warning(undefined, { headline: "Less rain" }), now);
    records.publish(warning(undefined, { headline: "No rain" }), now);

    expect(subjects(ask(first.cursor))).toEqual([
      "alert/alert_fire",
      "alert/alert_bole_rain",
    ]);
    expect(subjects(ask())).toHaveLength(2);
  });

  it("starts again when a cursor does not fit, and never fails", () => {
    records.publish(warning(), now);
    const { cursor } = ask();
    const [view] = cursor.split(".");

    for (const wrong of ["", "x", `${view}.2`, `${"0".repeat(16)}.1`]) {
      expect(ask(wrong || undefined)).toMatchObject({ startsAgain: true });
    }
    file.run(`DELETE FROM sync_feed`);
    records = serviceOf(fixture.serverKeyLabel);
    expect(ask(cursor)).toMatchObject({ startsAgain: true });
  });

  it("gives much in pages", () => {
    store.atOnce(() => {
      for (let index = 0; index <= maxPullChanges; index++) {
        const id = index.toString(16).padStart(24, "0");
        records.tellRevoked(`dev_${id}`, now);
      }
    });

    const first = ask();
    const rest = ask(first.cursor);

    expect(first.changes).toHaveLength(maxPullChanges);
    expect(first.hasMore).toBe(true);
    expect(rest).toMatchObject({ hasMore: false, startsAgain: false });
    expect(rest.changes).toHaveLength(1);
  });

  it("takes an alert back, and writes down both", () => {
    records.publish(warning(), now);
    const { cursor } = ask();

    expect(records.withdraw("alert/alert_bole_rain", now)).toBe(true);
    expect(records.withdraw("alert/alert_bole_rain", now)).toBe(false);
    expect(records.withdraw("alert/other", now)).toBe(false);

    expect(subjects(ask(cursor))).toEqual(["-alert/alert_bole_rain"]);
    expect(accounts.auditEvents()).toMatchObject([
      { action: "record.published", target: "alert/alert_bole_rain" },
      { action: "record.removed", target: "alert/alert_bole_rain" },
    ]);
  });

  it("removes an alert a week after its end, and nothing else", () => {
    records.publish(warning(), now);
    records.tellRevoked("dev_0123456789abcdef01234567", now);
    const { cursor } = ask();

    expect(ask(cursor, later(7.9)).changes).toEqual([]);
    expect(subjects(ask(cursor, later(8.1)))).toEqual([
      "-alert/alert_bole_rain",
    ]);
    expect(subjects(ask(undefined, later(3000)))).toEqual([
      "device/dev_0123456789abcdef01234567",
      "-alert/alert_bole_rain",
    ]);
  });

  it("puts other server keys beside the answer", () => {
    const { deviceId } = new ServerIdentity(
      testKey(fixture.secondServerKeyLabel),
    );
    expect(records.page({ type: recordsPullType })).not.toHaveProperty(
      "serverKeys",
    );

    records.publish(
      { payloadType: keys, payload: { serverIds: [deviceId] } },
      now,
    );

    const page = records.page({ type: recordsPullType }, now);
    expect(page.answer.changes).toEqual([]);
    const { payload, envelope } = decodeCompact(
      Buffer.from(page.serverKeys ?? "", "base64url"),
    );
    expect(payload).toEqual({ serverIds: [deviceId] });
    expect(hasValidSignature(envelope as MessageEnvelope)).toBe(true);
  });

  it("does not let anybody block a phone by hand, or undo it", () => {
    const deviceId = "dev_0123456789abcdef01234567";
    records.tellRevoked(deviceId, now);

    expect(() =>
      records.publish(
        { payloadType: "device.revoked.v1", payload: { deviceId } },
        now,
      ),
    ).toThrow("can be published");
    expect(() => records.withdraw(`device/${deviceId}`, now)).toThrow(
      "for good",
    );
    expect(subjects(ask())).toEqual([`device/${deviceId}`]);
  });

  it("takes only places that everybody may see on the map", () => {
    const { good, bad } = fixture.places;
    const kind = recordKinds.get(place);
    for (const payload of good) {
      expect([payload, kind?.isContent(payload)]).toEqual([payload, true]);
    }
    for (const payload of [...bad, null, [], "place"]) {
      expect([payload, kind?.isContent(payload)]).toEqual([payload, false]);
    }
  });

  it("gives a hazard and a blocked road an end, and no other place", () => {
    for (const payload of fixture.places.good) {
      const publish = (expiresAt?: string): string =>
        records.publish(
          { payloadType: place, payload, ...(expiresAt && { expiresAt }) },
          now,
        );
      if (payload.kind === "hazard" || payload.kind === "blockedRoad") {
        expect(() => publish()).toThrow("needs an end");
        expect(() => publish(later(30.1).toISOString())).toThrow(
          "needs an end",
        );
        expect(publish(later(1).toISOString())).toContain("place/");
      } else {
        expect(() => publish(later(1).toISOString())).toThrow("Only alerts");
        expect(publish()).toContain("place/");
      }
    }
  });

  it("does not believe that somebody confirmed a place tomorrow", () => {
    const payload = example(place);
    const publish = (confirmedAt: Date): string =>
      records.publish(
        {
          payloadType: place,
          payload: { ...payload, confirmedAt: confirmedAt.toISOString() },
        },
        now,
      );
    expect(publish(now)).toBe("place/place_meskel_shelter");
    expect(() => publish(later(0.001))).toThrow("in the future");
  });

  it("needs an end for an alert, and for no setting", () => {
    const { payloadType, payload } = warning();
    for (const expiresAt of [
      undefined,
      "soon",
      now.toISOString(),
      later(30.1).toISOString(),
    ]) {
      expect(() =>
        records.publish(
          { payloadType, payload, ...(expiresAt && { expiresAt }) },
          now,
        ),
      ).toThrow("needs an end");
    }
    const expiresAt = later(1).toISOString();
    expect(() =>
      records.publish({ payloadType: settings, payload: {}, expiresAt }, now),
    ).toThrow("Only alerts");
    expect(ask().changes).toEqual([]);
  });

  it("says no to everything that is no question", () => {
    for (const query of [
      undefined,
      {},
      { type: "sync.pull.v1" },
      { type: recordsPullType, after: ["a", "b"] },
      { type: recordsPullType, after: "a".repeat(129) },
      { type: recordsPullType, more: "1" },
    ]) {
      expect(() => records.page(query)).toThrow(
        expect.objectContaining({ reason: "notValid" }),
      );
    }
  });

  const number = (
    changes: Record<string, unknown>,
  ): Record<string, unknown> => ({
    numbers: [{ ...(example(numbers).numbers as object[])[0], ...changes }],
  });

  it.each<[string, Record<string, unknown>[]]>([
    [
      alert,
      [
        { alertId: "rain" },
        { alertId: "alert_Rain" },
        { category: "weather" },
        { source: "person" },
        { sender: "" },
        { headline: "a".repeat(121) },
        { headline: "Two\nlines" },
        { headline: "Turned \u202e round" },
        { area: " Bole" },
        { regionId: "bole" },
        { urgency: "now" },
        { severity: "high" },
        { certainty: "sure" },
        { steps: [] },
        { steps: [""] },
        { steps: "Go" },
        { steps: Array.from({ length: 9 }, () => "Go") },
        { more: 1 },
        { sender: undefined },
      ],
    ],
    [
      numbers,
      [
        { numbers: [] },
        { regionName: 1 },
        // Codes that change the settings of a phone.
        number({ number: "*21*0911#" }),
        number({ number: "907#" }),
        number({ number: "9 0 7" }),
        number({ number: "1" }),
        number({ number: "++907" }),
        number({ number: 907 }),
        number({ service: "army" }),
        number({ source: "" }),
        number({ isConfirmedByService: "yes" }),
        number({ checkedOn: "2026-02-30" }),
        number({ checkedOn: "yesterday" }),
      ],
    ],
    [
      settings,
      [
        { recordsEveryMinutes: 4 },
        { recordsEveryMinutes: 1441 },
        { changesEveryMinutes: 7.5 },
        { changesEveryMinutes: "10" },
        { sosWaitsSeconds: 0 },
        { constructor: 5 },
      ],
    ],
    [
      dropPoint,
      [
        { dropPointId: "bole" },
        { directions: "" },
        { latitudeE7: 900000001 },
        { longitudeE7: 38.79 },
      ],
    ],
    [
      download,
      [
        { kind: "language" },
        { kind: "app" },
        { version: 0 },
        { bytes: 0 },
        { sha256: "A".repeat(64) },
        { path: "https://example.org/a.pmtiles" },
        { path: "//example.org/a.pmtiles" },
        { path: "../secret.pem" },
        { path: "/maps/a.pmtiles" },
        { approvedBy: "Somebody" },
        { madeOn: undefined },
        { endsOn: "2027-02-30" },
        { endsOn: "2026-07-24" },
      ],
    ],
  ])("refuses a wrong %s before phones do", (payloadType, wrongs) => {
    const good = example(payloadType);
    const publish = (payload: unknown): string =>
      records.publish(
        {
          payloadType,
          payload,
          ...(payloadType === alert && { expiresAt: later(1).toISOString() }),
        },
        now,
      );
    expect(() => publish(good)).not.toThrow();

    for (const wrong of [null, [good], "", ...wrongs]) {
      const payload =
        typeof wrong === "object" && !Array.isArray(wrong) && wrong
          ? { ...good, ...wrong }
          : wrong;
      expect(() => publish(payload)).toThrow("not as in");
    }
  });

  it("needs a higher version for another file", () => {
    const publish = (changes: Record<string, unknown>): string =>
      records.publish(
        {
          payloadType: download,
          payload: { ...example(download), ...changes },
        },
        now,
      );
    const other = "0".repeat(64);
    publish({});
    // The same file may get a better name.
    publish({ name: "Addis Ababa and around" });

    for (const version of [2, 3]) {
      expect(() => publish({ version, sha256: other })).toThrow(
        "needs a version after 3",
      );
    }
    expect(ask().changes).toHaveLength(1);
    publish({ version: 4, sha256: other });
    publish({ downloadId: "download_map_other", version: 1, sha256: other });
    expect(ask().changes).toHaveLength(2);
  });

  it("has no language without the name of who approved it", () => {
    const language = fixture.records
      .map(({ payload }) => payload)
      .find(({ kind }) => kind === "language");
    const kind = recordKinds.get(download);
    expect(kind?.isContent(language)).toBe(true);
    for (const wrong of [
      { approvedBy: "" },
      { language: "Amharic" },
      { kind: "map" },
      { madeOn: "2026-07-24", endsOn: "2027-01-24" },
    ]) {
      expect(kind?.isContent({ ...language, ...wrong })).toBe(false);
    }
    const { approvedBy, ...nameless } = language ?? {};
    expect(approvedBy).toBeDefined();
    expect(kind?.isContent(nameless)).toBe(false);
  });

  it("names up to four other servers, each one once", () => {
    const id = (digit: number): string => `dev_${String(digit).repeat(24)}`;
    const isContent = (serverIds: unknown): boolean | undefined =>
      recordKinds.get(keys)?.isContent({ serverIds });
    expect(isContent([])).toBe(true);
    expect(isContent([1, 2, 3, 4].map(id))).toBe(true);
    expect(isContent([1, 2, 3, 4, 5].map(id))).toBe(false);
    expect(isContent([id(1), id(1)])).toBe(false);
    expect(isContent(["org_fire"])).toBe(false);
  });
});
