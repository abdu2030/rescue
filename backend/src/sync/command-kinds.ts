import { hasOnly } from "../protocol/message-envelope";

/**
 * What a phone says. It names the person, because the key of a phone stays the
 * same when somebody else signs in there.
 */
export interface CommandContent {
  accountId: string;
}

/** Something that a phone can tell its organisation. */
export interface CommandKind {
  isContent(payload: unknown): payload is CommandContent;

  /** What it is about. The latest command about it counts. */
  subjectOf(accountId: string, regionId?: string): string;
}

const mostAvailableMinutes = 7 * 24 * 60;

/** A subject belongs to one area for ever, so who may read it never changes. */
export function availabilityOf(accountId: string, regionId?: string): string {
  const subject = `availability/${accountId}`;
  return regionId === undefined ? subject : `${subject}/${regionId}`;
}

/** By `payloadType`. The lowest level of each is in `minimumTrustLevels`. */
export const commandKinds: ReadonlyMap<string, CommandKind> = new Map([
  [
    "member.availability.changed.v1",
    {
      isContent: (payload: unknown): payload is CommandContent =>
        hasOnly(payload, ["accountId", "availableMinutes"]) &&
        typeof payload.accountId === "string" &&
        Number.isInteger(payload.availableMinutes) &&
        Number(payload.availableMinutes) >= 0 &&
        Number(payload.availableMinutes) <= mostAvailableMinutes,
      subjectOf: availabilityOf,
    },
  ],
]);
