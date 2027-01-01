import { hasOnly } from "../protocol/message-envelope";
import { isText } from "../protocol/public-records";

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

  /**
   * What it is about. The latest command about it counts. A subject belongs to
   * one area and one reader for ever, so who may read it never changes.
   */
  subjectOf(payload: CommandContent, regionId?: string): string;

  /** The member that it is for, when it is for one. */
  readerOf?(payload: CommandContent): string;

  /** Only coordinators and administrators may say it. */
  isForLeaders?: boolean;
}

/** What somebody is asked to do. */
interface AssignmentContent extends CommandContent {
  assignmentId: string;
  assigneeId: string;
}

const mostAvailableMinutes = 7 * 24 * 60;

const assignmentFields = [
  "accountId",
  "assignmentId",
  "assigneeId",
  "isOpen",
  "title",
  "place",
];

const isAssignment = (payload: unknown): payload is AssignmentContent =>
  (hasOnly(payload, assignmentFields) ||
    (hasOnly(payload, [...assignmentFields, "incidentId"]) &&
      typeof payload.incidentId === "string" &&
      /^inc_[0-9a-f]{32}$/.test(payload.incidentId))) &&
  typeof payload.accountId === "string" &&
  typeof payload.assignmentId === "string" &&
  /^task_[0-9a-f]{32}$/.test(payload.assignmentId) &&
  typeof payload.assigneeId === "string" &&
  typeof payload.isOpen === "boolean" &&
  isText(payload.title, 120) &&
  isText(payload.place, 200);

export function availabilityOf(accountId: string, regionId?: string): string {
  const subject = `availability/${accountId}`;
  return regionId === undefined ? subject : `${subject}/${regionId}`;
}

/** By `payloadType`. The lowest level of each is in `minimumTrustLevels`. */
export const commandKinds: ReadonlyMap<string, CommandKind> = new Map<
  string,
  CommandKind
>([
  [
    "member.availability.changed.v1",
    {
      isContent: (payload: unknown): payload is CommandContent =>
        hasOnly(payload, ["accountId", "availableMinutes"]) &&
        typeof payload.accountId === "string" &&
        Number.isInteger(payload.availableMinutes) &&
        Number(payload.availableMinutes) >= 0 &&
        Number(payload.availableMinutes) <= mostAvailableMinutes,
      subjectOf: ({ accountId }, regionId): string =>
        availabilityOf(accountId, regionId),
    },
  ],
  [
    "assignment.changed.v1",
    {
      isContent: isAssignment,
      subjectOf: (payload, regionId): string => {
        const { assignmentId, assigneeId } = payload as AssignmentContent;
        const subject = `assignment/${assignmentId}/${assigneeId}`;
        return regionId === undefined ? subject : `${subject}/${regionId}`;
      },
      readerOf: (payload): string => (payload as AssignmentContent).assigneeId,
      isForLeaders: true,
    },
  ],
]);
