import { hasOnly, isRecord } from "./message-envelope";
import { isPoint, isTime } from "./public-records";

const sources = ["gps", "network", "pin"];

/**
 * Where something is, how exactly somebody knows that, since when, and from
 * what. See `docs/protocol/positions-v1.md`.
 */
export function isPosition(value: unknown): boolean {
  if (!isRecord(value)) return false;
  const { isRounded, ...position } = value;
  return (
    hasOnly(position, [
      "latitudeE7",
      "longitudeE7",
      "accuracyMeters",
      "capturedAt",
      "source",
    ]) &&
    isPoint(position) &&
    Number.isInteger(position.accuracyMeters) &&
    Number(position.accuracyMeters) >= 1 &&
    Number(position.accuracyMeters) <= 100_000 &&
    isTime(position.capturedAt) &&
    sources.some((source) => source === position.source) &&
    // A point that somebody chose is where they wanted it.
    (!("isRounded" in value) ||
      (isRounded === true && position.source !== "pin"))
  );
}
