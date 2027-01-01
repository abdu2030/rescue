import { Role } from "../protocol/authorisation-snapshot";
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
  subjectOf(accountId: string): string;
}

const mostAvailableMinutes = 7 * 24 * 60;

export function availabilityOf(accountId: string): string {
  return `availability/${accountId}`;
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

/** What a role proves about the writer of a message. */
export const provenTrustLevels: Readonly<Record<Role, number>> = {
  volunteer: 2,
  responder: 3,
  coordinator: 3,
  administrator: 3,
};
