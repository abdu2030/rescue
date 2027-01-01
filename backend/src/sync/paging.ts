import { createHash } from "node:crypto";

import { canonicalizeJson } from "../protocol/message-envelope";
import { maxPullChanges, maxPullSize } from "../protocol/sync-exchange";

/**
 * The first part of a cursor. Another one as soon as somebody may see something
 * else, so that an old cursor does not fit any more.
 */
export function viewOf(what: unknown[]): string {
  return createHash("sha256")
    .update(canonicalizeJson(what))
    .digest("hex")
    .slice(0, 16);
}

export function cursorAt(view: string, number: number): string {
  return `${view}.${number}`;
}

/** Null when the phone has to start again. */
export function positionIn(
  cursor: string | null,
  view: string,
  lastNumber: number,
): number | null {
  const [, of, number] =
    /^([0-9a-f]{16})\.(\d{1,15})$/.exec(cursor ?? "") ?? [];
  const position = Number(number);
  // A higher one is from a time that this storage does not know any more.
  return of === view && position <= lastNumber ? position : null;
}

/** As many as fit into one answer, and at least one. */
export function firstOf<T extends { message: string | null }>(
  changes: T[],
): T[] {
  let size = 0;
  const end = changes.findIndex(({ message }, index) => {
    const isFull = index === maxPullChanges || size >= maxPullSize;
    size += message?.length ?? 0;
    return isFull;
  });
  return end < 0 ? changes : changes.slice(0, end);
}
