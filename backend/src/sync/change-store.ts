import { Injectable } from "@nestjs/common";

import { newId } from "../accounts/secrets";
import { MessageEnvelope } from "../protocol/message-envelope";
import { SqliteFile } from "../storage/sqlite-file";

/** Where things stand with one subject of an organisation. */
export interface Change {
  subject: string;

  /** Who wrote it. */
  accountId: string;

  /** The member that it is for. Null when it is for those who lead. */
  readerId: string | null;

  /** The area that it is for. Null for the whole organisation. */
  regionId: string | null;

  /** The emergency that it is about. */
  incidentId: string | null;

  /** When it was written, if it says that something is over. */
  endedAt: number | null;

  /** In the compact form, as base64url. Null when there is nothing any more. */
  message: string | null;

  /** On the clock of this server. */
  writtenAt: number;
}

/** An emergency that somebody has to do with. */
export interface Work {
  incidentId: string;

  /** Null while they work on it. */
  endedAt: number | null;
}

/** What somebody may read. */
export interface Visible {
  /** Who sees only what they wrote and what is for them. Null for everything. */
  accountId: string | null;

  /** About these emergencies they also see what others said. */
  incidentIds: string[];

  /** None means everywhere. */
  regionIds: string[];
}

const changeColumns = `subject, account_id AS accountId,
  reader_id AS readerId, region_id AS regionId, incident_id AS incidentId,
  ended_at AS endedAt, message, written_at AS writtenAt`;

/**
 * What the members of organisations tell each other. Each change has a higher
 * number than all before it, and takes the place of the last one about the same
 * subject. So a phone that was away gets only what is true now.
 *
 * It is in the same file as the members, so that both change together.
 */
@Injectable()
export class ChangeStore {
  /** Another one after the data was lost, so that no old cursor fits. */
  readonly feedId: string;

  constructor(private readonly file: SqliteFile) {
    file.create(`
      CREATE TABLE IF NOT EXISTS sync_feed (
        only_one INTEGER PRIMARY KEY CHECK (only_one = 1),
        feed_id TEXT NOT NULL
      ) STRICT;

      -- Which commands came already. Not what they said.
      CREATE TABLE IF NOT EXISTS sync_commands (
        key_id TEXT NOT NULL,
        message_id TEXT NOT NULL,
        signature TEXT NOT NULL,
        accepted_at INTEGER NOT NULL,
        PRIMARY KEY (key_id, message_id)
      ) STRICT;
      CREATE INDEX IF NOT EXISTS sync_commands_by_time
        ON sync_commands (accepted_at);

      CREATE TABLE IF NOT EXISTS sync_changes (
        number INTEGER PRIMARY KEY AUTOINCREMENT,
        organisation_id TEXT NOT NULL,
        subject TEXT NOT NULL,
        account_id TEXT NOT NULL,
        region_id TEXT,
        message TEXT,
        written_at INTEGER NOT NULL,
        reader_id TEXT,
        incident_id TEXT,
        ended_at INTEGER,
        UNIQUE (organisation_id, subject)
      ) STRICT;
      CREATE INDEX IF NOT EXISTS sync_changes_in_order
        ON sync_changes (organisation_id, number);

      -- The area of each emergency, from the first command that named it.
      CREATE TABLE IF NOT EXISTS sync_incidents (
        organisation_id TEXT NOT NULL,
        incident_id TEXT NOT NULL,
        region_id TEXT,
        PRIMARY KEY (organisation_id, incident_id)
      ) STRICT;
    `);
    // Earlier versions did not have them.
    for (const [column, type] of [
      ["reader_id", "TEXT"],
      ["incident_id", "TEXT"],
      ["ended_at", "INTEGER"],
    ] as const) {
      const isThere = file.get(
        `SELECT 1 FROM pragma_table_info('sync_changes') WHERE name = ?`,
        [column],
      );
      if (!isThere) {
        file.create(`ALTER TABLE sync_changes ADD COLUMN ${column} ${type}`);
      }
    }
    file.create(`
      CREATE INDEX IF NOT EXISTS sync_changes_by_reader
        ON sync_changes (organisation_id, reader_id)
        WHERE reader_id IS NOT NULL;
    `);
    file.run(`INSERT OR IGNORE INTO sync_feed VALUES (1, ?)`, [newId("feed")]);
    this.feedId =
      file.get<{ feed_id: string }>(`SELECT feed_id FROM sync_feed`)?.feed_id ??
      "";
  }

  atOnce<T>(work: () => T): T {
    return this.file.atOnce(work);
  }

  accepted({
    signature,
    messageId,
  }: MessageEnvelope): { signature: string; acceptedAt: number } | undefined {
    return this.file.get(
      `SELECT signature, accepted_at AS acceptedAt FROM sync_commands
       WHERE key_id = ? AND message_id = ?`,
      [signature.keyId, messageId],
    );
  }

  noteAccepted({ signature, messageId }: MessageEnvelope, now: Date): void {
    this.file.run(`INSERT INTO sync_commands VALUES (?, ?, ?, ?)`, [
      signature.keyId,
      messageId,
      signature.value,
      now.getTime(),
    ]);
  }

  forgetAccepted(before: number): void {
    this.file.run(`DELETE FROM sync_commands WHERE accepted_at < ?`, [before]);
  }

  latest(organisationId: string, subject: string): Change | undefined {
    return this.file.get<Change>(
      `SELECT ${changeColumns}
       FROM sync_changes WHERE organisation_id = ? AND subject = ?`,
      [organisationId, subject],
    );
  }

  /**
   * Null for the whole organisation. The first command that names an emergency
   * decides it, and then it is [regionId].
   */
  areaOfIncident(
    organisationId: string,
    incidentId: string,
    regionId: string | null,
  ): string | null {
    const known = this.file.get<{ regionId: string | null }>(
      `SELECT region_id AS regionId FROM sync_incidents
       WHERE organisation_id = ? AND incident_id = ?`,
      [organisationId, incidentId],
    );
    return known ? known.regionId : regionId;
  }

  noteIncident(
    organisationId: string,
    incidentId: string,
    regionId: string | null,
  ): void {
    this.file.run(`INSERT OR IGNORE INTO sync_incidents VALUES (?, ?, ?)`, [
      organisationId,
      incidentId,
      regionId,
    ]);
  }

  /** The emergencies for which this person has or had an assignment. */
  workOf(organisationId: string, accountId: string): Work[] {
    return this.file.all<Work>(
      `SELECT incident_id AS incidentId, ended_at AS endedAt
       FROM sync_changes
       WHERE organisation_id = ? AND reader_id = ?
         AND incident_id IS NOT NULL AND message IS NOT NULL
       ORDER BY incident_id`,
      [organisationId, accountId],
    );
  }

  put(
    organisationId: string,
    {
      subject,
      accountId,
      readerId,
      regionId,
      incidentId,
      endedAt,
      message,
      writtenAt,
    }: Change,
  ): void {
    // Replacing gives a new number, which is higher than all others.
    this.file.run(
      `INSERT OR REPLACE INTO sync_changes
         (organisation_id, subject, account_id, reader_id, region_id,
          incident_id, ended_at, message, written_at)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      [
        organisationId,
        subject,
        accountId,
        readerId,
        regionId,
        incidentId,
        endedAt,
        message,
        writtenAt,
      ],
    );
  }

  /** Phones that know it will learn that there is nothing any more. */
  remove(organisationId: string, subject: string): void {
    const change = this.latest(organisationId, subject);
    if (change?.message) this.put(organisationId, { ...change, message: null });
  }

  /**
   * Removes what was for somebody who may not read it any more: everything when
   * they left, or what is for areas that are not in [regionIds].
   */
  removeFor(
    organisationId: string,
    readerId: string,
    regionIds: string[] = [],
  ): void {
    const lost = this.file.all<{ subject: string }>(
      `SELECT subject FROM sync_changes
       WHERE organisation_id = ?1 AND reader_id = ?2
         AND (json_array_length(?3) = 0
           OR region_id NOT IN (SELECT value FROM json_each(?3)))`,
      [organisationId, readerId, JSON.stringify(regionIds)],
    );
    for (const { subject } of lost) this.remove(organisationId, subject);
  }

  /**
   * In their order. What is for the whole organisation is for each area too, so
   * nobody misses it. What somebody wrote, they see in every area. Assignments
   * of others stay hidden from somebody who works on the same emergency.
   */
  after(
    number: number,
    organisationId: string,
    { accountId, incidentIds, regionIds }: Visible,
    most: number,
  ): (Change & { number: number })[] {
    return this.file.all(
      `SELECT number, ${changeColumns} FROM sync_changes
       WHERE organisation_id = ?1 AND number > ?2
         AND (account_id = ?3
           OR reader_id IS NULL
             AND incident_id IN (SELECT value FROM json_each(?6))
           OR (?3 IS NULL OR reader_id = ?3)
             AND (region_id IS NULL OR json_array_length(?4) = 0
               OR region_id IN (SELECT value FROM json_each(?4))))
       ORDER BY number LIMIT ?5`,
      [
        organisationId,
        number,
        accountId,
        JSON.stringify(regionIds),
        most,
        JSON.stringify(incidentIds),
      ],
    );
  }

  /** The highest number that was ever given, here and in other organisations. */
  lastNumber(): number {
    return (
      this.file.get<{ seq: number }>(
        `SELECT seq FROM sqlite_sequence WHERE name = 'sync_changes'`,
      )?.seq ?? 0
    );
  }
}
