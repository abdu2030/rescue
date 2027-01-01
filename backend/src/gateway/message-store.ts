import {
  canonicalizeJson,
  MessageEnvelope,
  signedContentOf,
} from "../protocol/message-envelope";
import { GatewayResult } from "../protocol/gateway-batch";
import { SqliteFile } from "../storage/sqlite-file";

/** A message as it is stored, without what it says. */
export interface KnownMessage {
  signature: string;
  receipt: string;
}

/**
 * The reports that arrived, on the disk of this server. They are locked, and
 * this server has no key for them.
 */
export class MessageStore {
  constructor(private readonly file: SqliteFile) {
    file.create(`
      CREATE TABLE IF NOT EXISTS messages (
        key_id TEXT NOT NULL,
        message_id TEXT NOT NULL,
        writer_id TEXT NOT NULL,
        incident_id TEXT NOT NULL,
        payload_type TEXT NOT NULL,
        begins_incident INTEGER NOT NULL,
        received_at INTEGER NOT NULL,
        envelope TEXT NOT NULL,
        payload TEXT NOT NULL,
        signature TEXT NOT NULL,
        receipt TEXT NOT NULL,
        PRIMARY KEY (key_id, message_id)
      ) STRICT;
      CREATE UNIQUE INDEX IF NOT EXISTS one_beginning
        ON messages (key_id, incident_id) WHERE begins_incident = 1;
      CREATE INDEX IF NOT EXISTS messages_of_writer
        ON messages (writer_id, received_at);

      CREATE TABLE IF NOT EXISTS answers (
        batch_key TEXT PRIMARY KEY,
        batch_hash TEXT NOT NULL,
        results TEXT NOT NULL,
        given_at INTEGER NOT NULL
      ) STRICT;

      CREATE TABLE IF NOT EXISTS receipt_counter (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        value INTEGER NOT NULL
      ) STRICT;
      INSERT OR IGNORE INTO receipt_counter VALUES (1, 0);
    `);
  }

  close(): void {
    this.file.close();
  }

  /** Keeps all of it or nothing. */
  atOnce<T>(work: () => T): T {
    return this.file.atOnce(work);
  }

  find(envelope: MessageEnvelope): KnownMessage | undefined {
    return this.file.get<KnownMessage>(
      `SELECT signature, receipt FROM messages
       WHERE key_id = ? AND message_id = ?`,
      [envelope.signature.keyId, envelope.messageId],
    );
  }

  /** Whether another message of this writer began the same incident. */
  hasBegun(envelope: MessageEnvelope): boolean {
    return (
      this.file.get(
        `SELECT 1 FROM messages
         WHERE key_id = ? AND incident_id = ? AND begins_incident = 1`,
        [envelope.signature.keyId, incidentOf(envelope)],
      ) !== undefined
    );
  }

  add(
    envelope: MessageEnvelope,
    payload: string,
    receipt: string,
    now: Date,
  ): void {
    this.file.run(
      `INSERT INTO messages VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      [
        envelope.signature.keyId,
        envelope.messageId,
        envelope.logicalClock.nodeId,
        incidentOf(envelope),
        envelope.payloadType,
        beginsIncident(envelope) ? 1 : 0,
        now.getTime(),
        // Over how many phones it came is nobody's business here.
        canonicalizeJson(signedContentOf(envelope)),
        payload,
        envelope.signature.value,
        receipt,
      ],
    );
  }

  /** How many this writer has sent since then, of an SOS or of all the rest. */
  countOf(writerId: string, since: number, isSos: boolean): number {
    const row = this.file.get<{ count: number }>(
      `SELECT count(*) AS count FROM messages
       WHERE writer_id = ? AND received_at > ?
         AND (payload_type = 'incident.sos.created.v1') = ?`,
      [writerId, since, isSos ? 1 : 0],
    );
    return row?.count ?? 0;
  }

  /** The numbers of the receipts of this server never repeat. */
  nextCounter(): number {
    const row = this.file.get<{ value: number }>(
      `UPDATE receipt_counter SET value = value + 1 RETURNING value`,
    );
    if (!row) throw new Error("There is no counter for receipts.");
    return row.value;
  }

  answerTo(
    batchKey: string,
  ): { batchHash: string; results: GatewayResult[] } | undefined {
    const row = this.file.get<{ batch_hash: string; results: string }>(
      `SELECT batch_hash, results FROM answers WHERE batch_key = ?`,
      [batchKey],
    );
    return (
      row && {
        batchHash: row.batch_hash,
        results: JSON.parse(row.results) as GatewayResult[],
      }
    );
  }

  /** The number of the batch is not stored: with it, the keys could be guessed. */
  keepAnswer(
    batchKey: string,
    batchHash: string,
    results: GatewayResult[],
    now: Date,
  ): void {
    this.file.run(`DELETE FROM answers WHERE given_at < ?`, [
      now.getTime() - answerLifetime,
    ]);
    this.file.run(`INSERT INTO answers VALUES (?, ?, ?, ?)`, [
      batchKey,
      batchHash,
      JSON.stringify(results),
      now.getTime(),
    ]);
  }
}

/** A phone repeats a request within minutes. */
const answerLifetime = 24 * 60 * 60 * 1000;

const beginnings = ["incident.sos.created.v1", "incident.report.created.v1"];

export function beginsIncident(envelope: MessageEnvelope): boolean {
  return beginnings.includes(envelope.payloadType);
}

function incidentOf(envelope: MessageEnvelope): string {
  return envelope.audience.incidentId ?? "";
}
