import { Injectable } from "@nestjs/common";
import { createHash } from "node:crypto";

import { AccountStore, Membership, Session } from "../accounts/account-store";
import { Refusal } from "../accounts/refusal";
import { UploadLimits } from "../gateway/upload-limits";
import {
  assertPayloadMatchesHash,
  canonicalizeJson,
  decodeCompact,
  encodeCompact,
  hasValidSignature,
  isRecord,
  MessageEnvelope,
  validateMessageEnvelope,
} from "../protocol/message-envelope";
import {
  CommandResult,
  maxPullChanges,
  maxPullSize,
  pullAnswerType,
  pushAnswerType,
  readSyncPull,
  readSyncPush,
  SignedAnswer,
  SyncChange,
  SyncCommand,
  SyncPullAnswer,
  SyncPushAnswer,
} from "../protocol/sync-exchange";
import { ServerIdentity } from "../server-identity/server-identity";
import { Change, ChangeStore, Visible } from "./change-store";
import { commandKinds } from "./command-kinds";
import {
  Command,
  CommandProblem,
  heardAs,
  lifetimeOf,
  problemWithMember,
  problemWithOrigin,
  Sender,
} from "./command-rules";

export interface SyncRules {
  /** Practice and real use never mix. */
  isExercise: boolean;
}

/** A phone repeats a command much sooner. */
const hour = 60 * 60 * 1000;
const memoryOfCommands = 30 * 24 * hour;

/**
 * What registered phones tell their organisations, and what they get from there.
 *
 * Every command stands for itself: one that is refused stops no other, and one
 * that comes again changes nothing.
 */
@Injectable()
export class SyncService {
  /** Of one phone in an hour. So nobody can fill the audit list with nonsense. */
  static readonly mostRefusalsWritten = 20;

  private readonly pushLimits = new UploadLimits();
  private readonly pullLimits = new UploadLimits();

  constructor(
    private readonly accounts: AccountStore,
    private readonly changes: ChangeStore,
    private readonly identity: ServerIdentity,
    private readonly rules: SyncRules,
  ) {}

  push(
    session: Session,
    body: unknown,
    now = new Date(),
  ): SignedAnswer<SyncPushAnswer> {
    const sender = senderOf(session);
    const push = readSyncPush(body);
    if (!push) throw new Refusal("notValid");
    const { pushId, sentAt, commands } = push;
    const wait = this.pushLimits.take(sender.deviceId, commands.length, now);
    if (wait > 0) throw new Refusal("busy", wait);

    const results = this.changes.atOnce(() => {
      this.changes.forgetAccepted(now.getTime() - memoryOfCommands);
      return commands.map((command) =>
        this.take(command, sender, Date.parse(sentAt), now),
      );
    });
    return this.signed({
      type: pushAnswerType,
      pushId,
      deviceId: sender.deviceId,
      serverTime: now.toISOString(),
      results,
    });
  }

  pull(
    session: Session,
    query: unknown,
    now = new Date(),
  ): SignedAnswer<SyncPullAnswer> {
    const { accountId, deviceId } = senderOf(session);
    const question = readSyncPull(query);
    if (!question) throw new Refusal("notValid");
    const { organisationId, after } = question;
    const wait = this.pullLimits.take(deviceId, 1, now);
    if (wait > 0) throw new Refusal("busy", wait);
    const member = this.membershipOf(accountId, organisationId);
    if (!member) throw new Refusal("notAllowed");

    const view = this.viewOf(member);
    const known = this.positionIn(after, view);
    const found = this.changes.after(
      known ?? 0,
      organisationId,
      visibleFor(member),
      maxPullChanges + 1,
    );
    const page = firstOf(found);
    return this.signed({
      type: pullAnswerType,
      deviceId,
      organisationId,
      after,
      serverTime: now.toISOString(),
      startsAgain: known === null,
      changes: page.map(shown),
      cursor: `${view}.${page.at(-1)?.number ?? known ?? 0}`,
      hasMore: page.length < found.length,
    });
  }

  /** Nothing is accepted without a line in the audit list. */
  private take(
    command: SyncCommand,
    sender: Sender,
    sentAt: number,
    now: Date,
  ): CommandResult {
    const { commandId } = command;
    const read = readCommand(command);
    const result =
      typeof read === "string" ? read : this.apply(read, sender, sentAt, now);
    if (typeof result !== "string") {
      return { commandId, outcome: "accepted", at: result.toISOString() };
    }
    const written = this.accounts.refusedSince(
      sender.deviceId,
      now.getTime() - hour,
    );
    if (written < SyncService.mostRefusalsWritten) {
      const envelope = typeof read === "string" ? null : read.envelope;
      this.note("command.refused", commandId, envelope, result, sender, now);
    }
    return { commandId, outcome: "refused", reason: heardAs[result] };
  }

  /** When it was accepted, or why not. */
  private apply(
    command: Command,
    sender: Sender,
    sentAt: number,
    now: Date,
  ): Date | CommandProblem {
    const { kind, envelope, payload } = command;
    const { organisationId = "", regionId } = envelope.audience;
    const { accountId } = sender;
    const wrongOrigin = problemWithOrigin(
      command,
      sender,
      this.rules.isExercise,
    );
    if (wrongOrigin) return wrongOrigin;

    const before = this.changes.accepted(envelope);
    if (before) {
      // The phone did not hear the answer, and asks again.
      return before.signature === envelope.signature.value
        ? new Date(before.acceptedAt)
        : "numberUsed";
    }
    // Both times are from the clock of the phone, so it may be wrong.
    const age = Math.max(0, sentAt - Date.parse(envelope.createdAt));
    if (age >= lifetimeOf(envelope)) return "tooOld";
    const member = this.membershipOf(accountId, organisationId);
    const notAllowed = problemWithMember(envelope, member);
    if (notAllowed) return notAllowed;

    this.changes.noteAccepted(envelope, now);
    const { messageId } = envelope;
    this.note("command.accepted", messageId, envelope, null, sender, now);
    const subject = kind.subjectOf(accountId, regionId);
    const writtenAt = now.getTime() - age;
    const latest = this.changes.latest(organisationId, subject);
    if (isLater(envelope, writtenAt, latest)) {
      const message = encodeCompact(envelope, payload).toString("base64url");
      this.changes.put(organisationId, {
        subject,
        accountId,
        regionId: regionId ?? null,
        message,
        writtenAt,
      });
    }
    return now;
  }

  /** Never what the command says. Without an envelope, nothing in it is proven. */
  private note(
    action: "command.accepted" | "command.refused",
    commandId: string,
    envelope: MessageEnvelope | null,
    detail: CommandProblem | null,
    { accountId, deviceId }: Sender,
    now: Date,
  ): void {
    const named = envelope?.audience.organisationId;
    this.accounts.note({
      at: now.getTime(),
      action,
      actorId: accountId,
      organisationId:
        typeof named === "string" && this.accounts.hasOrganisation(named)
          ? named
          : null,
      target: envelope?.payloadType ?? "unknown",
      detail,
      deviceId,
      correlationId: commandId,
    });
  }

  private membershipOf(
    accountId: string,
    organisationId: string,
  ): Membership | undefined {
    return this.accounts
      .membershipsOf(accountId)
      .find((membership) => membership.organisationId === organisationId);
  }

  /** Another one as soon as somebody may see something else. */
  private viewOf({
    organisationId,
    accountId,
    role,
    regionIds,
  }: Membership): string {
    return createHash("sha256")
      .update(
        canonicalizeJson([
          this.changes.feedId,
          organisationId,
          accountId,
          role,
          regionIds,
        ]),
      )
      .digest("hex")
      .slice(0, 16);
  }

  /** Null when the phone has to start again. */
  private positionIn(cursor: string | null, view: string): number | null {
    const [, of, number] =
      /^([0-9a-f]{16})\.(\d{1,15})$/.exec(cursor ?? "") ?? [];
    const position = Number(number);
    // A higher one is from a time that this storage does not know any more.
    return of === view && position <= this.changes.lastNumber()
      ? position
      : null;
  }

  private signed<T extends object>(answer: T): SignedAnswer<T> {
    return { answer, signature: this.identity.signatureOf(answer) };
  }
}

function senderOf({ accountId, deviceId }: Session): Sender {
  if (deviceId === null) throw new Refusal("notRegistered");
  return { accountId, deviceId };
}

function readCommand({
  commandId,
  message,
}: SyncCommand): Command | CommandProblem {
  try {
    const { envelope, payload } = decodeCompact(
      Buffer.from(message, "base64url"),
    );
    const type = isRecord(envelope) && envelope.payloadType;
    if (typeof type !== "string") return "notValid";
    const kind = commandKinds.get(type);
    if (!kind) return "notKnown";
    if (validateMessageEnvelope(envelope).length > 0) return "notValid";
    const valid = envelope as MessageEnvelope;
    assertPayloadMatchesHash(payload, valid);
    return valid.messageId === commandId &&
      hasValidSignature(valid) &&
      kind.isContent(payload)
      ? { kind, envelope: valid, payload }
      : "notValid";
  } catch {
    return "notValid";
  }
}

/**
 * Commands arrive in any order. One phone counts what it writes, which is better
 * than every clock. Between two phones of a person only the time is left.
 */
function isLater(
  { logicalClock }: MessageEnvelope,
  writtenAt: number,
  latest: Change | undefined,
): boolean {
  if (!latest?.message) return true;
  const { envelope } = decodeCompact(Buffer.from(latest.message, "base64url"));
  const before = (envelope as MessageEnvelope).logicalClock;
  return before.nodeId === logicalClock.nodeId
    ? logicalClock.counter > before.counter
    : writtenAt >= latest.writtenAt;
}

/** Who leads sees everybody in their areas. Others see what they wrote. */
function visibleFor({ accountId, role, regionIds }: Membership): Visible {
  return role === "coordinator" || role === "administrator"
    ? { accountId: null, regionIds }
    : { accountId, regionIds: [] };
}

/** As many as fit into one answer, and at least one. */
function firstOf<T extends Change>(changes: T[]): T[] {
  let size = 0;
  const end = changes.findIndex(({ message }, index) => {
    const isFull = index === maxPullChanges || size >= maxPullSize;
    size += message?.length ?? 0;
    return isFull;
  });
  return end < 0 ? changes : changes.slice(0, end);
}

function shown({ subject, accountId, message, writtenAt }: Change): SyncChange {
  return message === null
    ? { subject, removed: true }
    : {
        subject,
        accountId,
        writtenAt: new Date(writtenAt).toISOString(),
        message,
      };
}
