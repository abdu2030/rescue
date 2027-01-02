import { hasOnly, isRecord } from "./message-envelope";
import { alertWords, hasHiddenSigns, isPoint, isText } from "./public-records";

/** What a member says about an emergency. See `incident-changes-v1.md`. */
export interface IncidentChange {
  accountId: string;
  incidentId: string;
  changes: Record<string, { value: unknown; seen: string[] }>;
  note?: string;
  isDecision?: true;
}

const mostSeen = 20;
const longestNote = 1000;

const isYesOrNo = (value: unknown): boolean => typeof value === "boolean";

/** Somebody put a pin on a map. How exactly depends on how near they looked. */
const isPosition = (value: unknown): boolean =>
  hasOnly(value, ["latitudeE7", "longitudeE7", "accuracyMeters", "source"]) &&
  isPoint(value) &&
  Number.isInteger(value.accuracyMeters) &&
  Number(value.accuracyMeters) >= 1 &&
  Number(value.accuracyMeters) <= 100_000 &&
  value.source === "pin";

/** What an answer to each question can be. */
const questions: ReadonlyMap<string, (value: unknown) => boolean> = new Map<
  string,
  (value: unknown) => boolean
>([
  [
    "incidentType",
    (value): boolean =>
      alertWords.category.some((category) => category === value),
  ],
  [
    "urgency",
    (value): boolean =>
      ["lifeThreatening", "high", "soon", "information"].some(
        (urgency) => urgency === value,
      ),
  ],
  [
    "peopleAffected",
    (value): boolean =>
      Number.isInteger(value) && Number(value) >= 0 && Number(value) <= 999,
  ],
  ["hasInjuredOrTrapped", isYesOrNo],
  ["hasAccessibilityNeeds", isYesOrNo],
  ["hasImmediateHazard", isYesOrNo],
  ["place", (value): boolean => isText(value, 200)],
  ["position", isPosition],
]);

export const isIncidentId = (value: unknown): value is string =>
  typeof value === "string" && /^inc_[0-9a-f]{32}$/.test(value);

const isAnswer = ([question, answer]: [string, unknown]): boolean =>
  hasOnly(answer, ["value", "seen"]) &&
  questions.get(question)?.(answer.value) === true &&
  Array.isArray(answer.seen) &&
  answer.seen.length <= mostSeen &&
  new Set(answer.seen).size === answer.seen.length &&
  answer.seen.every(
    (id) => typeof id === "string" && /^msg_[0-9a-f]{32}$/.test(id),
  );

/** As [isText], with several lines. */
const isNote = (value: unknown): boolean =>
  typeof value === "string" &&
  value.length <= longestNote &&
  value.trim() === value &&
  value !== "" &&
  !hasHiddenSigns(value.replaceAll("\n", ""));

export function isIncidentChange(payload: unknown): payload is IncidentChange {
  if (!isRecord(payload)) return false;
  const { note, isDecision, ...others } = payload;
  if (!hasOnly(others, ["accountId", "incidentId", "changes"])) return false;
  const { accountId, incidentId, changes } = others;
  if (!isRecord(changes)) return false;
  const answers = Object.entries(changes);
  return (
    typeof accountId === "string" &&
    isIncidentId(incidentId) &&
    answers.every(isAnswer) &&
    ("note" in payload ? isNote(note) : answers.length > 0) &&
    (!("isDecision" in payload) || (isDecision === true && answers.length > 0))
  );
}
