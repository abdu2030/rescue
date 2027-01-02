import { Injectable } from "@nestjs/common";

import { SqliteFile } from "../storage/sqlite-file";

/** Where things stand with one subject. */
export interface PublicRecord {
  subject: string;

  /** In the compact form, as base64url. Null when there is nothing any more. */
  message: string | null;

  /** Until when it counts. */
  endsAt: number;
}

const keysSubject = "server/keys";

/**
 * What everybody may know. Each record has a higher number than all before it,
 * and takes the place of the last one about the same subject.
 *
 * It is in the same file as the devices, so that a blocked phone is published in
 * the same moment.
 */
@Injectable()
export class PublicRecordStore {
  constructor(private readonly file: SqliteFile) {
    file.create(`
      CREATE TABLE IF NOT EXISTS public_records (
        number INTEGER PRIMARY KEY AUTOINCREMENT,
        subject TEXT NOT NULL UNIQUE,
        message TEXT,
        ends_at INTEGER NOT NULL
      ) STRICT;
      CREATE INDEX IF NOT EXISTS public_records_by_end
        ON public_records (ends_at) WHERE message IS NOT NULL;
    `);
  }

  atOnce<T>(work: () => T): T {
    return this.file.atOnce(work);
  }

  /** The highest number that was ever given. */
  lastNumber(): number {
    return (
      this.file.get<{ seq: number }>(
        `SELECT seq FROM sqlite_sequence WHERE name = 'public_records'`,
      )?.seq ?? 0
    );
  }

  /** It gets the number after {@link lastNumber}. */
  put({ subject, message, endsAt }: PublicRecord): void {
    this.file.run(
      `INSERT OR REPLACE INTO public_records (subject, message, ends_at)
       VALUES (?, ?, ?)`,
      [subject, message, endsAt],
    );
  }

  latest(subject: string): PublicRecord | undefined {
    return this.file.get<PublicRecord>(
      `SELECT subject, message, ends_at AS endsAt
       FROM public_records WHERE subject = ?`,
      [subject],
    );
  }

  /** The messages about all subjects of one kind. */
  startingWith(start: string): string[] {
    return this.file
      .all<{ message: string }>(
        `SELECT message FROM public_records
         WHERE message IS NOT NULL AND substr(subject, 1, ?) = ?`,
        [start.length, start],
      )
      .map(({ message }) => message);
  }

  /** Returns false when there is nothing about it. */
  remove(subject: string): boolean {
    const record = this.latest(subject);
    if (!record?.message) return false;
    this.put({ ...record, message: null });
    return true;
  }

  /** Phones that know them learn that there is nothing any more. */
  removeEnded(before: number): void {
    const ended = this.file.all<{ subject: string }>(
      `SELECT subject FROM public_records
       WHERE message IS NOT NULL AND ends_at < ?`,
      [before],
    );
    for (const { subject } of ended) this.remove(subject);
  }

  /** The other keys that phones should believe. They stand beside every answer. */
  serverKeys(): string | null {
    return this.latest(keysSubject)?.message ?? null;
  }

  /** In their order, without the keys. */
  after(number: number, most: number): (PublicRecord & { number: number })[] {
    return this.file.all(
      `SELECT number, subject, message, ends_at AS endsAt FROM public_records
       WHERE number > ? AND subject != '${keysSubject}'
       ORDER BY number LIMIT ?`,
      [number, most],
    );
  }
}
