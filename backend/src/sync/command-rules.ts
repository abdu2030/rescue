import { Membership } from "../accounts/account-store";
import { Role } from "../protocol/authorisation-snapshot";
import { MessageEnvelope, messageLifetime } from "../protocol/message-envelope";
import { CommandRefusal } from "../protocol/sync-exchange";
import { Work } from "./change-store";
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
  otherIncident: "notValid",
  otherPhone: "notAllowed",
  otherPerson: "notAllowed",
  otherAudience: "notAllowed",
  otherUse: "notAllowed",
  goesTooFar: "notAllowed",
  tooOld: "tooOld",
  notMember: "notAllowed",
  roleTooLow: "notAllowed",
  otherArea: "notAllowed",
  readerNotMember: "notAllowed",
  readerOtherArea: "notAllowed",
  notTheirWork: "notAllowed",
} as const satisfies Record<string, CommandRefusal>;

export type CommandProblem = keyof typeof heardAs;

/** What a role proves about the writer of a message. */
const provenTrustLevels: Readonly<Record<Role, number>> = {
  volunteer: 2,
  responder: 3,
  coordinator: 3,
  administrator: 3,
};

/** Who may tell others what to do, and sees what they say. */
export function isLeader({ role }: Membership): boolean {
  return role === "coordinator" || role === "administrator";
}

/** What is wrong with the command itself, whatever the person may do now. */
export function problemWithOrigin(
  { envelope, payload }: Command,
  sender: Sender,
  isExercise: boolean,
): CommandProblem | null {
  const { audience, hopLimit, logicalClock } = envelope;
  if (logicalClock.nodeId !== sender.deviceId) return "otherPhone";
  if (payload.accountId !== sender.accountId) return "otherPerson";
  // A command that is about an incident names it inside.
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
  { kind, envelope: { audience, trustLevel }, payload }: Command,
  member: Membership | undefined,
): CommandProblem | null {
  if (!member) return "notMember";
  if (
    trustLevel > provenTrustLevels[member.role] ||
    (kind.isForLeaders(payload) && !isLeader(member))
  ) {
    return "roleTooLow";
  }
  const { regionIds } = member;
  const isTheirs =
    regionIds.length === 0
      ? audience.regionId === undefined
      : regionIds.some((regionId) => regionId === audience.regionId);
  return isTheirs ? null : "otherArea";
}

/** Whether the person that the command is for could read it. */
export function problemWithReader(
  { audience }: MessageEnvelope,
  reader: Membership | undefined,
): CommandProblem | null {
  if (!reader) return "readerNotMember";
  const { regionIds } = reader;
  return audience.regionId === undefined ||
    regionIds.length === 0 ||
    regionIds.includes(audience.regionId)
    ? null
    : "readerOtherArea";
}

/**
 * Whether the person has to do with the emergency. It belongs to [regionId], or
 * to the whole organisation. What somebody wrote before their [work] on it ended
 * still counts, however late it arrives.
 */
export function problemWithIncident(
  { audience }: MessageEnvelope,
  incidentId: string,
  regionId: string | null,
  member: Membership,
  work: Work[],
  writtenAt: number,
): CommandProblem | null {
  if (isLeader(member)) {
    return regionId === null ||
      member.regionIds.length === 0 ||
      audience.regionId === regionId
      ? null
      : "otherArea";
  }
  return work.some(
    (it) =>
      it.incidentId === incidentId &&
      (it.endedAt === null || writtenAt <= it.endedAt),
  )
    ? null
    : "notTheirWork";
}

export function lifetimeOf({ createdAt, expiresAt }: MessageEnvelope): number {
  return Date.parse(expiresAt) - Date.parse(createdAt);
}
