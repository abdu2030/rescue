import { hasOnly, isRecord, MessagePriority } from "./message-envelope";
import { SignedAnswer } from "./sync-exchange";

/** What the phone has to know about one subject now. */
export type PublicRecordChange =
  | {
      /** A later record replaces everything about the same subject. */
      subject: string;

      /** In the compact form, as base64url. */
      message: string;
    }
  | { subject: string; removed: true };

export interface PublicRecordsAnswer {
  type: typeof recordsAnswerType;
  after: string | null;
  serverTime: string;

  /** What the phone has and does not get again is gone. */
  startsAgain: boolean;
  changes: PublicRecordChange[];
  cursor: string;
  hasMore: boolean;
}

export interface SignedPublicRecords extends SignedAnswer<PublicRecordsAnswer> {
  /** Beside the answer, so that it can be read before its signature counts. */
  serverKeys?: string;
}

export const recordsPullType = "public.records.pull.v1";
export const recordsAnswerType = "public.records.answer.v1";
export const alertType = "public.alert.issued.v1";
export const revokedType = "device.revoked.v1";
export const serverKeysType = "server.keys.published.v1";
export const downloadType = "download.published.v1";
export const placeType = "place.published.v1";

/** The last cursor, which is null the first time, or why there is none. */
export function readRecordsPull(
  query: unknown,
): { after: string | null } | null {
  if (!hasOnly(query, ["type"]) && !hasOnly(query, ["type", "after"])) {
    return null;
  }
  const { type, after = null } = query;
  return type === recordsPullType &&
    (after === null || (typeof after === "string" && after.length <= 128))
    ? { after }
    : null;
}

type Content = Record<string, unknown>;

/** Something that this server tells everybody. */
export interface RecordKind {
  isContent(payload: unknown): payload is Content;

  /** What it is about. The latest record about it counts. */
  subjectOf(payload: Content): string;
  priorityOf(payload: Content): MessagePriority;

  /** Over how many phones it may travel one day. */
  hopLimit: number;

  /** Whether it counts only for a short time. Otherwise it may have no end. */
  needsEnd?(payload: Content): boolean;
}

const fetchedOnly = {
  hopLimit: 0,
  priorityOf: (): MessagePriority => "low",
};

/** Such as those that turn the direction of a text. */
export const hasHiddenSigns = (text: string): boolean =>
  /[\p{Cc}\p{Cf}\p{Zl}\p{Zp}]/u.test(text);

/** One line without hidden signs, so that a text shows what it is. */
export const isText = (value: unknown, most: number): value is string =>
  typeof value === "string" &&
  value.length <= most &&
  value.trim() === value &&
  value !== "" &&
  !hasHiddenSigns(value);

const isId = (value: unknown, prefix: string): value is string =>
  typeof value === "string" &&
  value.startsWith(`${prefix}_`) &&
  /^[a-z0-9_]{1,60}$/.test(value.slice(prefix.length + 1));

const isDeviceId = (value: unknown): value is string =>
  typeof value === "string" && /^dev_[0-9a-f]{24}$/.test(value);

const isIntegerIn = (value: unknown, from: number, to: number): boolean =>
  Number.isInteger(value) && Number(value) >= from && Number(value) <= to;

const isOneOf = (value: unknown, allowed: readonly string[]): boolean =>
  typeof value === "string" && allowed.includes(value);

const isListOf = (
  value: unknown,
  most: number,
  isItem: (item: unknown) => boolean,
): value is unknown[] =>
  Array.isArray(value) && value.length <= most && value.every(isItem);

const isDay = (value: unknown): boolean =>
  typeof value === "string" &&
  /^\d{4}-\d{2}-\d{2}$/.test(value) &&
  !Number.isNaN(Date.parse(value)) &&
  new Date(value).toISOString().startsWith(value);

/**
 * What an alert may say. The first list is that of `message-envelope-v1.md`, and
 * the others have the words of the Common Alerting Protocol 1.2.
 */
export const alertWords = {
  category: [
    "medical",
    "fire",
    "flood",
    "buildingCollapse",
    "violence",
    "missingOrTrapped",
    "road",
    "powerOrGas",
    "other",
  ],
  source: ["authority", "organisation"],
  urgency: ["immediate", "expected", "future", "past", "unknown"],
  severity: ["extreme", "severe", "moderate", "minor", "unknown"],
  certainty: ["observed", "likely", "possible", "unlikely", "unknown"],
} as const;

const isEmergencyNumber = (value: unknown): boolean =>
  hasOnly(value, [
    "service",
    "number",
    "source",
    "isConfirmedByService",
    "checkedOn",
  ]) &&
  isOneOf(value.service, ["ambulance", "fire", "police"]) &&
  // Some numbers with * or # change the settings of a phone.
  typeof value.number === "string" &&
  /^\+?[0-9]{2,15}$/.test(value.number) &&
  isText(value.source, 120) &&
  typeof value.isConfirmedByService === "boolean" &&
  isDay(value.checkedOn);

/** The app has the same limits built in. */
const settings: ReadonlyMap<string, (value: unknown) => boolean> = new Map([
  ["recordsEveryMinutes", (value): boolean => isIntegerIn(value, 5, 1440)],
  ["changesEveryMinutes", (value): boolean => isIntegerIn(value, 5, 1440)],
]);

const downloadFields = [
  "downloadId",
  "kind",
  "name",
  "version",
  "bytes",
  "sha256",
  "path",
];

const isFile = (payload: Content): boolean =>
  isId(payload.downloadId, "download") &&
  isText(payload.name, 80) &&
  isIntegerIn(payload.version, 1, 1_000_000) &&
  isIntegerIn(payload.bytes, 1, 2 ** 40) &&
  typeof payload.sha256 === "string" &&
  /^[0-9a-f]{64}$/.test(payload.sha256) &&
  // Never to another server, and never out of the folder.
  typeof payload.path === "string" &&
  payload.path.length <= 200 &&
  /^[a-z0-9-]+(\/[a-z0-9-]+)*\.[a-z0-9]+$/.test(payload.path);

/** Between the two days, the map shows the area well enough. */
const isMap = (payload: unknown): payload is Content =>
  hasOnly(payload, [...downloadFields, "madeOn", "endsOn"]) &&
  payload.kind === "map" &&
  isFile(payload) &&
  isDay(payload.madeOn) &&
  isDay(payload.endsOn) &&
  String(payload.madeOn) < String(payload.endsOn);

export const isTime = (value: unknown): value is string =>
  typeof value === "string" &&
  /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z$/.test(value) &&
  !Number.isNaN(Date.parse(value)) &&
  new Date(value).toISOString() === value;

/** Where something is, in ten millionths of a degree. */
export const isPoint = ({ latitudeE7, longitudeE7 }: Content): boolean =>
  isIntegerIn(latitudeE7, -90e7, 90e7) &&
  isIntegerIn(longitudeE7, -180e7, 180e7);

/**
 * What everybody may see on the map. Emergencies and teams are not among them,
 * because only members of an organisation may know where those are.
 */
const placeKinds = [
  "shelter",
  "hospital",
  "safePoint",
  "hazard",
  "blockedRoad",
] as const;

/** What only some kinds have, and whether it can be left out. */
const isRestOfPlace = (kind: unknown, rest: Content): boolean => {
  if (kind === "shelter") {
    const { state, freePlaces = 0, ...others } = rest;
    return (
      isOneOf(state, ["open", "full", "closed"]) &&
      isIntegerIn(freePlaces, 0, 100_000) &&
      // A full or closed shelter has no free places to count.
      (!("freePlaces" in rest) || state === "open") &&
      Object.keys(others).length === 0
    );
  }
  if (kind === "hazard") {
    return (
      hasOnly(rest, ["radiusMeters"]) &&
      isIntegerIn(rest.radiusMeters, 10, 50_000)
    );
  }
  return Object.keys(rest).length === 0;
};

const isPlace = (payload: unknown): payload is Content => {
  if (!isRecord(payload)) return false;
  const {
    placeId,
    kind,
    regionId,
    name,
    latitudeE7,
    longitudeE7,
    source,
    confirmedAt,
    note,
    ...rest
  } = payload;
  return (
    isId(placeId, "place") &&
    isOneOf(kind, placeKinds) &&
    isId(regionId, "region") &&
    isText(name, 80) &&
    isPoint({ latitudeE7, longitudeE7 }) &&
    isText(source, 120) &&
    isTime(confirmedAt) &&
    (!("note" in payload) || isText(note, 200)) &&
    isRestOfPlace(kind, rest)
  );
};

/** By `payloadType`. See `docs/protocol/public-records-v1.md`. */
export const recordKinds: ReadonlyMap<string, RecordKind> = new Map([
  [
    alertType,
    {
      isContent: (payload: unknown): payload is Content =>
        hasOnly(payload, [
          "alertId",
          "category",
          "source",
          "sender",
          "regionId",
          "area",
          "headline",
          "urgency",
          "severity",
          "certainty",
          "steps",
        ]) &&
        isId(payload.alertId, "alert") &&
        Object.entries(alertWords).every(([field, words]) =>
          isOneOf(payload[field], words),
        ) &&
        isText(payload.sender, 120) &&
        isId(payload.regionId, "region") &&
        isText(payload.area, 120) &&
        isText(payload.headline, 120) &&
        isListOf(payload.steps, 8, (step) => isText(step, 200)) &&
        payload.steps.length > 0,
      subjectOf: ({ alertId }): string => `alert/${String(alertId)}`,
      priorityOf: ({ severity }): MessagePriority =>
        isOneOf(severity, ["extreme", "severe"]) ? "critical" : "urgent",
      hopLimit: 7,
      needsEnd: (): boolean => true,
    },
  ],
  [
    revokedType,
    {
      isContent: (payload: unknown): payload is Content =>
        hasOnly(payload, ["deviceId"]) && isDeviceId(payload.deviceId),
      subjectOf: ({ deviceId }): string => `device/${String(deviceId)}`,
      priorityOf: (): MessagePriority => "urgent",
      hopLimit: 7,
    },
  ],
  [
    "emergency.numbers.published.v1",
    {
      ...fetchedOnly,
      isContent: (payload: unknown): payload is Content =>
        hasOnly(payload, ["regionId", "regionName", "numbers"]) &&
        isId(payload.regionId, "region") &&
        isText(payload.regionName, 80) &&
        isListOf(payload.numbers, 20, isEmergencyNumber) &&
        payload.numbers.length > 0,
      subjectOf: ({ regionId }): string => `numbers/${String(regionId)}`,
    },
  ],
  [
    "service.settings.published.v1",
    {
      ...fetchedOnly,
      isContent: (payload: unknown): payload is Content =>
        isRecord(payload) &&
        Object.entries(payload).every(([name, value]) =>
          settings.get(name)?.(value),
        ),
      subjectOf: (): string => "settings",
    },
  ],
  [
    "courier.drop-point.published.v1",
    {
      ...fetchedOnly,
      isContent: (payload: unknown): payload is Content =>
        hasOnly(payload, [
          "dropPointId",
          "regionId",
          "name",
          "directions",
          "latitudeE7",
          "longitudeE7",
        ]) &&
        isId(payload.dropPointId, "drop") &&
        isId(payload.regionId, "region") &&
        isText(payload.name, 80) &&
        isText(payload.directions, 200) &&
        isPoint(payload),
      subjectOf: ({ dropPointId }): string =>
        `dropPoint/${String(dropPointId)}`,
    },
  ],
  [
    placeType,
    {
      ...fetchedOnly,
      isContent: isPlace,
      subjectOf: ({ placeId }): string => `place/${String(placeId)}`,
      // Otherwise people would stay away from a road for ever.
      needsEnd: ({ kind }): boolean => isOneOf(kind, ["hazard", "blockedRoad"]),
    },
  ],
  [
    downloadType,
    {
      ...fetchedOnly,
      isContent: (payload: unknown): payload is Content =>
        isMap(payload) ||
        // Nobody may read a safety text that no person approved.
        (hasOnly(payload, [...downloadFields, "language", "approvedBy"]) &&
          payload.kind === "language" &&
          typeof payload.language === "string" &&
          /^[a-z]{2,3}$/.test(payload.language) &&
          isText(payload.approvedBy, 120) &&
          isFile(payload)),
      subjectOf: ({ downloadId }): string => `download/${String(downloadId)}`,
    },
  ],
  [
    serverKeysType,
    {
      ...fetchedOnly,
      isContent: (payload: unknown): payload is Content =>
        hasOnly(payload, ["serverIds"]) &&
        isListOf(payload.serverIds, 4, isDeviceId) &&
        new Set(payload.serverIds).size === payload.serverIds.length,
      subjectOf: (): string => "server/keys",
    },
  ],
] satisfies [string, RecordKind][]);
