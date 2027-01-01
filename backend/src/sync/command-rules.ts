import { Membership } from "../accounts/account-store";
import { Role } from "../protocol/authorisation-snapshot";
import { MessageEnvelope, messageLifetime } from "../protocol/message-envelope";
import { CommandRefusal } from "../protocol/sync-exchange";
import { CommandContent, CommandKind } from "./command-kinds";

/** The phone that is signed in, and whose it is. */
export interface Sender {
  deviceId: string;
  accountId: string;
}

export interface Command {
  kind: CommandKind;
  envelope: MessageEnvelope;
  payload: CommandContent;
}

/**
 * Why a command was refused, for the audit list, and what the phone hears of it.
 * The phone hears less, so that nobody finds out from outside which organisations
 * and areas there are.
 */
export const heardAs = {
  notKnown: "notKnown",
  notValid: "notValid",
  numberUsed: "notValid",
  otherPhone: "notAllowed",
  otherPerson: "notAllowed",
  otherAudience: "notAllowed",
  otherUse: "notAllowed",
  goesTooFar: "notAllowed",
  tooOld: "tooOld",
  notMember: "notAllowed",
  roleTooLow: "notAllowed",
  otherArea: "notAllowed",
} as const satisfies Record<string, CommandRefusal>;

export type CommandProblem = keyof typeof heardAs;

/** What a role proves about the writer of a message. */
const provenTrustLevels: Readonly<Record<Role, number>> = {
  volunteer: 2,
  responder: 3,
  coordinator: 3,
  administrator: 3,
};

/** What is wrong with the command itself, whatever the person may do now. */
export function problemWithOrigin(
  { envelope, payload }: Command,
  sender: Sender,
  isExercise: boolean,
): CommandProblem | null {
  const { audience, hopLimit, logicalClock } = envelope;
  if (logicalClock.nodeId !== sender.deviceId) return "otherPhone";
  if (payload.accountId !== sender.accountId) return "otherPerson";
  // Also an incident, because this server does not know who works on which.
  const isForOrganisation =
    audience.type === "organisation" &&
    Object.keys(audience).every((field) =>
      ["type", "organisationId", "regionId"].includes(field),
    );
  if (!isForOrganisation) return "otherAudience";
  if (envelope.exercise !== isExercise) return "otherUse";
  if (hopLimit !== 0 || lifetimeOf(envelope) > messageLifetime) {
    return "goesTooFar";
  }
  return null;
}

/** What the person may not do at this moment. */
export function problemWithMember(
  { audience, trustLevel }: MessageEnvelope,
  member: Membership | undefined,
): CommandProblem | null {
  if (!member) return "notMember";
  if (trustLevel > provenTrustLevels[member.role]) return "roleTooLow";
  const { regionIds } = member;
  const isTheirs =
    regionIds.length === 0
      ? audience.regionId === undefined
      : regionIds.some((regionId) => regionId === audience.regionId);
  return isTheirs ? null : "otherArea";
}

export function lifetimeOf({ createdAt, expiresAt }: MessageEnvelope): number {
  return Date.parse(expiresAt) - Date.parse(createdAt);
}
