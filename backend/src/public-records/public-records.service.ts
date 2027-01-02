import { Injectable } from "@nestjs/common";

import { AccountStore } from "../accounts/account-store";
import { Refusal } from "../accounts/refusal";
import { decodeCompact } from "../protocol/message-envelope";
import {
  downloadType,
  placeType,
  PublicRecordsAnswer,
  readRecordsPull,
  RecordKind,
  recordKinds,
  recordsAnswerType,
  revokedType,
  SignedPublicRecords,
} from "../protocol/public-records";
import { maxPullChanges } from "../protocol/sync-exchange";
import { ServerIdentity } from "../server-identity/server-identity";
import { ChangeStore } from "../sync/change-store";
import { cursorAt, firstOf, positionIn, viewOf } from "../sync/paging";
import { PublicRecordStore } from "./public-record-store";

/** What whoever runs the server wants to tell everybody. */
export interface Publication {
  payloadType: string;
  payload: unknown;

  /** Only for an alert, a hazard, or a blocked road. */
  expiresAt?: string;
}

export interface PublicRecordRules {
  /** Practice and real use never mix. */
  isExercise: boolean;
}

const day = 24 * 60 * 60 * 1000;
export const longestWarning = 30 * day;
export const shownAfterEnd = 7 * day;

/** Records without an end of their own count until there is another one. */
export const lasting = 10 * 365 * day;

/** What the server tells everybody. See `docs/protocol/public-records-v1.md`. */
@Injectable()
export class PublicRecords {
  constructor(
    private readonly store: PublicRecordStore,
    private readonly accounts: AccountStore,
    private readonly changes: ChangeStore,
    private readonly identity: ServerIdentity,
    private readonly rules: PublicRecordRules,
  ) {}

  /** For whoever asks. Nothing about the question is kept. */
  page(query: unknown, now = new Date()): SignedPublicRecords {
    const question = readRecordsPull(query);
    if (!question) throw new Refusal("notValid");
    const { after } = question;
    this.store.removeEnded(now.getTime() - shownAfterEnd);

    const view = viewOf([this.changes.feedId, recordsAnswerType]);
    const known = positionIn(after, view, this.store.lastNumber());
    const found = this.store.after(known ?? 0, maxPullChanges + 1);
    const page = firstOf(found);
    const answer: PublicRecordsAnswer = {
      type: recordsAnswerType,
      after,
      serverTime: now.toISOString(),
      startsAgain: known === null,
      changes: page.map(({ subject, message }) =>
        message === null ? { subject, removed: true } : { subject, message },
      ),
      cursor: cursorAt(view, page.at(-1)?.number ?? known ?? 0),
      hasMore: page.length < found.length,
    };
    const serverKeys = this.store.serverKeys();
    return {
      answer,
      signature: this.identity.signatureOf(answer),
      ...(serverKeys === null ? {} : { serverKeys }),
    };
  }

  /**
   * Returns the subject. Throws an error that says what is wrong, because the
   * phones would refuse it without a word.
   */
  publish(
    { payloadType, payload, expiresAt }: Publication,
    now = new Date(),
  ): string {
    const kind = recordKinds.get(payloadType);
    if (!kind || payloadType === revokedType) {
      throw new Error(`Nothing of the kind "${payloadType}" can be published.`);
    }
    if (!kind.isContent(payload)) {
      throw new Error("The payload is not as in public-records-v1.md.");
    }
    const needsEnd = kind.needsEnd?.(payload) ?? false;
    const endsAt = endOf(expiresAt, needsEnd, now);
    if (
      payloadType === placeType &&
      Date.parse(String(payload.confirmedAt)) > now.getTime()
    ) {
      throw new Error("Nobody can have confirmed it in the future.");
    }
    return this.store.atOnce(() => {
      if (payloadType === downloadType) this.checkVersion(kind, payload);
      const subject = this.write(payloadType, kind, payload, endsAt, now);
      this.note("record.published", subject, now);
      return subject;
    });
  }

  /** Whether everybody may load this file now. */
  offers(path: string): boolean {
    return this.store
      .startingWith("download/")
      .some((message) => contentOf(message).path === path);
  }

  /** Returns false when there is no such record. */
  withdraw(subject: string, now = new Date()): boolean {
    if (subject.startsWith("device/")) {
      throw new Error("A phone is blocked for good.");
    }
    return this.store.atOnce(() => {
      const wasThere = this.store.remove(subject);
      if (wasThere) this.note("record.removed", subject, now);
      return wasThere;
    });
  }

  /** Call it in the transaction that blocks the phone. */
  tellRevoked(deviceId: string, now: Date): void {
    const kind = recordKinds.get(revokedType) as RecordKind;
    this.write(revokedType, kind, { deviceId }, now.getTime() + lasting, now);
  }

  /** A phone looks only at the number to know which of two files is newer. */
  private checkVersion(
    kind: RecordKind,
    payload: Record<string, unknown>,
  ): void {
    const message = this.store.latest(kind.subjectOf(payload))?.message;
    if (!message) return;
    const before = contentOf(message);
    if (
      Number(payload.version) <= Number(before.version) &&
      payload.sha256 !== before.sha256
    ) {
      throw new Error(
        `Another file needs a version after ${String(before.version)}.`,
      );
    }
  }

  private write(
    payloadType: string,
    kind: RecordKind,
    payload: Record<string, unknown>,
    endsAt: number,
    now: Date,
  ): string {
    const subject = kind.subjectOf(payload);
    const { regionId } = payload;
    const message = this.identity.messageWith(payload, {
      counter: this.store.lastNumber() + 1,
      createdAt: now,
      expiresAt: new Date(endsAt),
      priority: kind.priorityOf(payload),
      exercise: this.rules.isExercise,
      audience: {
        type: "public",
        ...(typeof regionId === "string" ? { regionId } : {}),
      },
      hopLimit: kind.hopLimit,
      payloadType,
      encryption: { mode: "none" },
    });
    this.store.put({ subject, message, endsAt });
    return subject;
  }

  private note(
    action: "record.published" | "record.removed",
    subject: string,
    now: Date,
  ): void {
    this.accounts.note({
      at: now.getTime(),
      action,
      actorId: null,
      organisationId: null,
      target: subject,
      detail: null,
    });
  }
}

function contentOf(message: string): Record<string, unknown> {
  const { payload } = decodeCompact(Buffer.from(message, "base64url"));
  return payload as Record<string, unknown>;
}

function endOf(
  expiresAt: string | undefined,
  needsEnd: boolean,
  now: Date,
): number {
  if (!needsEnd) {
    if (expiresAt !== undefined) {
      throw new Error("Only alerts, hazards, and blocked roads have an end.");
    }
    return now.getTime() + lasting;
  }
  const end = Date.parse(expiresAt ?? "");
  const length = end - now.getTime();
  if (!(length > 0 && length <= longestWarning)) {
    throw new Error("This needs an end in the next 30 days.");
  }
  return end;
}
