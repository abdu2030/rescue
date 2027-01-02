import {
  IncidentChange,
  isIncidentChange,
  isIncidentId,
} from "../protocol/incident-change";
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
  subjectOf(payload: CommandContent, messageId: string): string;

  /** The member that it is for, when it is for one. */
  readerOf?(payload: CommandContent): string;

  /** The emergency that it is about, when it is about one. */
  incidentOf?(payload: CommandContent): string | undefined;

  /** Whether it ends what was there about its subject. */
  isEnd?(payload: CommandContent): boolean;

  /** Only coordinators and administrators may say it. */
  isForLeaders(payload: CommandContent): boolean;

  /**
   * Each one stays for ever. Who works on the emergency may write and read it,
   * and nobody else who does not lead.
   */
  isHistory?: boolean;
}

/** What somebody is asked to do. */
interface AssignmentContent extends CommandContent {
  assignmentId: string;
  assigneeId: string;
  isOpen: boolean;
  incidentId?: string;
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
      isIncidentId(payload.incidentId))) &&
  typeof payload.accountId === "string" &&
  typeof payload.assignmentId === "string" &&
  /^task_[0-9a-f]{32}$/.test(payload.assignmentId) &&
  typeof payload.assigneeId === "string" &&
  typeof payload.isOpen === "boolean" &&
  isText(payload.title, 120) &&
  isText(payload.place, 200);

/** What is about an area has its id at the end. */
export function inArea(subject: string, regionId?: string | null): string {
  return regionId ? `${subject}/${regionId}` : subject;
}

export const availabilityOf = (accountId: string): string =>
  `availability/${accountId}`;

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
      subjectOf: ({ accountId }): string => availabilityOf(accountId),
      isForLeaders: (): boolean => false,
    },
  ],
  [
    "assignment.changed.v1",
    {
      isContent: isAssignment,
      subjectOf: (payload): string => {
        const { assignmentId, assigneeId } = payload as AssignmentContent;
        return `assignment/${assignmentId}/${assigneeId}`;
      },
      readerOf: (payload): string => (payload as AssignmentContent).assigneeId,
      incidentOf: (payload): string | undefined =>
        (payload as AssignmentContent).incidentId,
      isEnd: (payload): boolean => !(payload as AssignmentContent).isOpen,
      isForLeaders: (): boolean => true,
    },
  ],
  [
    "incident.changed.v1",
    {
      isContent: isIncidentChange,
      subjectOf: (payload, messageId): string =>
        `incident/${(payload as IncidentChange).incidentId}/${messageId}`,
      incidentOf: (payload): string => (payload as IncidentChange).incidentId,
      isForLeaders: (payload): boolean =>
        (payload as IncidentChange).isDecision === true,
      isHistory: true,
    },
  ],
]);
