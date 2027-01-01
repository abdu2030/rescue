import { hasOnly, SignatureMetadata } from "./message-envelope";

/** A message of a phone for its organisation. */
export interface SyncCommand {
  /** The number of the message, so that each result names its command. */
  commandId: string;

  /** In the compact form, as base64url. */
  message: string;
}

export interface SyncPush {
  type: typeof pushType;
  pushId: string;

  /** What the clock of the phone shows now. It is often wrong. */
  sentAt: string;
  commands: SyncCommand[];
}

/** Why the server did not take a command. */
export type CommandRefusal = "notValid" | "notAllowed" | "tooOld" | "notKnown";

export type CommandResult = { commandId: string } & (
  | { outcome: "accepted"; at: string }
  | { outcome: "refused"; reason: CommandRefusal }
);

export interface SyncPushAnswer {
  type: typeof pushAnswerType;
  pushId: string;
  deviceId: string;
  serverTime: string;

  /** One for each command, in the same order. */
  results: CommandResult[];
}

export interface SyncPull {
  organisationId: string;

  /** Null the first time. */
  after: string | null;
}

export type SyncChange =
  | {
      /** A later change replaces everything about the same subject. */
      subject: string;

      /** The author, as this server proved it. */
      accountId: string;

      /** On the clock of this server. */
      writtenAt: string;
      message: string;
    }
  | { subject: string; removed: true };

export interface SyncPullAnswer {
  type: typeof pullAnswerType;
  deviceId: string;
  organisationId: string;
  after: string | null;
  serverTime: string;

  /** What the phone has and does not get again is gone. */
  startsAgain: boolean;
  changes: SyncChange[];
  cursor: string;
  hasMore: boolean;
}

/** A phone believes an answer only with the signature of this server. */
export interface SignedAnswer<T> {
  answer: T;
  signature: SignatureMetadata;
}

export const pushType = "sync.push.v1";
export const pushAnswerType = "sync.push.answer.v1";
export const pullType = "sync.pull.v1";
export const pullAnswerType = "sync.pull.answer.v1";
export const maxPushCommands = 20;
export const maxPullChanges = 100;

/** After that many signs of messages, the rest comes with the next answer. */
export const maxPullSize = 160 * 1024;

/** Null for everything that is not exactly a push. */
export function readSyncPush(body: unknown): SyncPush | null {
  if (!hasOnly(body, ["type", "pushId", "sentAt", "commands"])) return null;
  const { type, pushId, sentAt, commands } = body;
  const isPush =
    type === pushType &&
    typeof pushId === "string" &&
    /^push_[0-9a-f]{32}$/.test(pushId) &&
    isTime(sentAt) &&
    Array.isArray(commands) &&
    commands.length > 0 &&
    commands.length <= maxPushCommands &&
    commands.every(isCommand) &&
    new Set(commands.map(({ commandId }) => commandId)).size ===
      commands.length;
  return isPush ? (body as unknown as SyncPush) : null;
}

function isCommand(value: unknown): value is SyncCommand {
  return (
    hasOnly(value, ["commandId", "message"]) &&
    typeof value.commandId === "string" &&
    /^msg_[0-9a-f]{32}$/.test(value.commandId) &&
    typeof value.message === "string"
  );
}

/** As `Date.toISOString` writes it, and as the phones write it. */
function isTime(value: unknown): value is string {
  if (typeof value !== "string") return false;
  const time = new Date(value);
  return !Number.isNaN(time.getTime()) && time.toISOString() === value;
}

/** Null for everything that is not exactly this question. */
export function readSyncPull(query: unknown): SyncPull | null {
  const isFirst = hasOnly(query, ["type", "organisation"]);
  if (!isFirst && !hasOnly(query, ["type", "organisation", "after"])) {
    return null;
  }
  const { type, organisation, after = null } = query;
  if (
    type !== pullType ||
    typeof organisation !== "string" ||
    !/^org_[a-z0-9_]{1,60}$/.test(organisation) ||
    !(after === null || (typeof after === "string" && after.length <= 128))
  ) {
    return null;
  }
  return { organisationId: organisation, after };
}
