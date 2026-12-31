import type { DatabaseSync } from "node:sqlite";

import { Role } from "../protocol/authorisation-snapshot";
import { DeviceRegistration } from "../protocol/device-registration";

export interface Account {
  id: string;
  email: string;
  password: string;
}

export interface Session {
  tokenHash: string;
  accountId: string;

  /** Null until the phone proved which one it is, and always on the web. */
  deviceId: string | null;
  createdAt: number;
  usedAt: number;

  /** When the person typed the password last. */
  passwordAt: number;
  challengeHash: string | null;
  challengeUntil: number | null;
}

export type DeviceState = "active" | "signedOut" | "revoked";

export interface Device {
  id: string;
  accountId: string;
  publicKey: string;
  label: string;
  platform: string;
  appVersion: string;
  capabilities: string;
  state: DeviceState;
  registeredAt: number;
  seenAt: number;
}

export interface Membership {
  accountId: string;
  organisationId: string;
  organisationName: string;
  email: string;
  role: Role;
  since: number;
}

export function isAdministrator({ role }: Membership): boolean {
  return role === "administrator";
}

export interface Invitation {
  organisationId: string;
  email: string;
  role: Role;
  expiresAt: number;
}

export type AuditAction =
  | "organisation.created"
  | "invitation.created"
  | "invitation.accepted"
  | "member.removed"
  | "account.created"
  | "account.signedIn"
  | "account.signInRefused"
  | "device.registered"
  | "device.signedOut"
  | "device.revoked"
  | "authorisation.issued";

export interface AuditEvent {
  at: number;
  action: AuditAction;

  /** Null when it was done on the server itself. */
  actorId: string | null;
  organisationId: string | null;
  target: string;
  detail: string | null;
}

/**
 * Who may do what, on the disk of this server. It is another file than the one
 * with the reports, because it holds addresses of people.
 */
export class AccountStore {
  private readonly database: DatabaseSync;

  /** `:memory:` keeps nothing. It is only for tests. */
  constructor(path: string) {
    // Jest 29 does not find this module with an import.
    const { DatabaseSync } = process.getBuiltinModule("node:sqlite");
    this.database = new DatabaseSync(path);
    // A withdrawn phone must stay withdrawn after a power cut.
    this.database.exec(`
      PRAGMA journal_mode = WAL;
      PRAGMA synchronous = FULL;
      PRAGMA busy_timeout = 5000;
      PRAGMA foreign_keys = ON;

      CREATE TABLE IF NOT EXISTS organisations (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        created_at INTEGER NOT NULL
      ) STRICT;

      CREATE TABLE IF NOT EXISTS accounts (
        id TEXT PRIMARY KEY,
        email TEXT NOT NULL UNIQUE,
        password TEXT NOT NULL,
        created_at INTEGER NOT NULL
      ) STRICT;

      CREATE TABLE IF NOT EXISTS memberships (
        account_id TEXT NOT NULL REFERENCES accounts (id),
        organisation_id TEXT NOT NULL REFERENCES organisations (id),
        role TEXT NOT NULL,
        since INTEGER NOT NULL,
        PRIMARY KEY (account_id, organisation_id)
      ) STRICT;

      CREATE TABLE IF NOT EXISTS invitations (
        organisation_id TEXT NOT NULL REFERENCES organisations (id),
        email TEXT NOT NULL,
        role TEXT NOT NULL,
        code_hash TEXT NOT NULL UNIQUE,
        expires_at INTEGER NOT NULL,
        PRIMARY KEY (organisation_id, email)
      ) STRICT;

      CREATE TABLE IF NOT EXISTS devices (
        id TEXT PRIMARY KEY,
        account_id TEXT NOT NULL REFERENCES accounts (id),
        public_key TEXT NOT NULL,
        label TEXT NOT NULL,
        platform TEXT NOT NULL,
        app_version TEXT NOT NULL,
        capabilities TEXT NOT NULL,
        state TEXT NOT NULL,
        registered_at INTEGER NOT NULL,
        seen_at INTEGER NOT NULL
      ) STRICT;
      CREATE INDEX IF NOT EXISTS devices_of_account ON devices (account_id);

      CREATE TABLE IF NOT EXISTS sessions (
        token_hash TEXT PRIMARY KEY,
        account_id TEXT NOT NULL REFERENCES accounts (id),
        device_id TEXT REFERENCES devices (id),
        created_at INTEGER NOT NULL,
        used_at INTEGER NOT NULL,
        password_at INTEGER NOT NULL,
        challenge_hash TEXT,
        challenge_until INTEGER
      ) STRICT;

      -- In the order in which phones will have to learn them.
      CREATE TABLE IF NOT EXISTS revocations (
        number INTEGER PRIMARY KEY AUTOINCREMENT,
        device_id TEXT NOT NULL UNIQUE REFERENCES devices (id),
        reason TEXT NOT NULL,
        revoked_by TEXT NOT NULL REFERENCES accounts (id),
        revoked_at INTEGER NOT NULL
      ) STRICT;

      CREATE TABLE IF NOT EXISTS audit_events (
        number INTEGER PRIMARY KEY AUTOINCREMENT,
        at INTEGER NOT NULL,
        action TEXT NOT NULL,
        actor_id TEXT,
        organisation_id TEXT,
        target TEXT NOT NULL,
        detail TEXT
      ) STRICT;
      CREATE TRIGGER IF NOT EXISTS audit_is_never_changed
        BEFORE UPDATE ON audit_events
        BEGIN SELECT RAISE(ABORT, 'Audit events never change.'); END;
      CREATE TRIGGER IF NOT EXISTS audit_is_never_deleted
        BEFORE DELETE ON audit_events
        BEGIN SELECT RAISE(ABORT, 'Audit events never change.'); END;
    `);
  }

  close(): void {
    this.database.close();
  }

  /** Keeps all of it or nothing. */
  atOnce<T>(work: () => T): T {
    this.database.exec("BEGIN IMMEDIATE");
    try {
      const result = work();
      this.database.exec("COMMIT");
      return result;
    } catch (error) {
      if (this.database.isTransaction) this.database.exec("ROLLBACK");
      throw error;
    }
  }

  addOrganisation(id: string, name: string, now: Date): void {
    this.run(`INSERT INTO organisations VALUES (?, ?, ?)`, [
      id,
      name,
      now.getTime(),
    ]);
  }

  addAccount({ id, email, password }: Account, now: Date): void {
    this.run(`INSERT INTO accounts VALUES (?, ?, ?, ?)`, [
      id,
      email,
      password,
      now.getTime(),
    ]);
  }

  accountWith(email: string): Account | undefined {
    return this.get<Account>(
      `SELECT id, email, password FROM accounts WHERE email = ?`,
      [email],
    );
  }

  account(id: string): Account | undefined {
    return this.get<Account>(
      `SELECT id, email, password FROM accounts WHERE id = ?`,
      [id],
    );
  }

  /** Another role replaces the one before. */
  setMembership(
    accountId: string,
    organisationId: string,
    role: Role,
    now: Date,
  ): void {
    this.run(
      `INSERT INTO memberships VALUES (?, ?, ?, ?)
       ON CONFLICT DO UPDATE SET role = excluded.role`,
      [accountId, organisationId, role, now.getTime()],
    );
  }

  removeMembership(accountId: string, organisationId: string): void {
    this.run(
      `DELETE FROM memberships WHERE account_id = ? AND organisation_id = ?`,
      [accountId, organisationId],
    );
  }

  membershipsOf(accountId: string): Membership[] {
    return this.all<Membership>(
      `${selectMemberships} WHERE account_id = ? ORDER BY organisation_id`,
      [accountId],
    );
  }

  membersOf(organisationId: string): Membership[] {
    return this.all<Membership>(
      `${selectMemberships} WHERE organisation_id = ? ORDER BY email`,
      [organisationId],
    );
  }

  /** Without this person, nobody could manage the organisation any more. */
  isLastAdministrator(accountId: string, organisationId: string): boolean {
    const all = this.membersOf(organisationId).filter(isAdministrator);
    return all.length === 1 && all[0]?.accountId === accountId;
  }

  /** A new one for the same address replaces the one before. */
  addInvitation(
    codeHash: string,
    { organisationId, email, role, expiresAt }: Invitation,
  ): void {
    this.run(`INSERT OR REPLACE INTO invitations VALUES (?, ?, ?, ?, ?)`, [
      organisationId,
      email,
      role,
      codeHash,
      expiresAt,
    ]);
  }

  invitation(codeHash: string): Invitation | undefined {
    return this.get<Invitation>(
      `SELECT organisation_id AS organisationId, email, role,
         expires_at AS expiresAt
       FROM invitations WHERE code_hash = ?`,
      [codeHash],
    );
  }

  removeInvitation(codeHash: string): void {
    this.run(`DELETE FROM invitations WHERE code_hash = ?`, [codeHash]);
  }

  addSession(
    session: Pick<Session, "tokenHash" | "accountId">,
    now: Date,
  ): void {
    const time = now.getTime();
    this.run(`INSERT INTO sessions VALUES (?, ?, NULL, ?, ?, ?, NULL, NULL)`, [
      session.tokenHash,
      session.accountId,
      time,
      time,
      time,
    ]);
  }

  session(tokenHash: string): Session | undefined {
    return this.get<Session>(
      `SELECT token_hash AS tokenHash, account_id AS accountId,
         device_id AS deviceId, created_at AS createdAt, used_at AS usedAt,
         password_at AS passwordAt, challenge_hash AS challengeHash,
         challenge_until AS challengeUntil
       FROM sessions WHERE token_hash = ?`,
      [tokenHash],
    );
  }

  noteUse(session: Session, now: Date): void {
    this.run(`UPDATE sessions SET used_at = ? WHERE token_hash = ?`, [
      now.getTime(),
      session.tokenHash,
    ]);
    if (session.deviceId === null) return;
    this.run(`UPDATE devices SET seen_at = ? WHERE id = ?`, [
      now.getTime(),
      session.deviceId,
    ]);
  }

  notePassword(tokenHash: string, now: Date): void {
    this.run(`UPDATE sessions SET password_at = ? WHERE token_hash = ?`, [
      now.getTime(),
      tokenHash,
    ]);
  }

  /** Null ends the challenge, because each one counts once. */
  setChallenge(
    tokenHash: string,
    challenge: { hash: string; until: number } | null,
  ): void {
    this.run(
      `UPDATE sessions SET challenge_hash = ?, challenge_until = ?
       WHERE token_hash = ?`,
      [challenge?.hash ?? null, challenge?.until ?? null, tokenHash],
    );
  }

  removeSession(tokenHash: string): void {
    this.run(`DELETE FROM sessions WHERE token_hash = ?`, [tokenHash]);
  }

  removeOldSessions(before: { created: number; used: number }): void {
    this.run(`DELETE FROM sessions WHERE created_at < ? OR used_at < ?`, [
      before.created,
      before.used,
    ]);
  }

  device(id: string): Device | undefined {
    return this.get<Device>(`${selectDevices} WHERE id = ?`, [id]);
  }

  devicesOf(accountId: string): Device[] {
    return this.all<Device>(
      `${selectDevices} WHERE account_id = ? ORDER BY registered_at, id`,
      [accountId],
    );
  }

  /** From now on this session speaks for the device, and no other one does. */
  register(
    device: Pick<Device, "id" | "accountId" | "publicKey">,
    { label, platform, appVersion, capabilities }: DeviceRegistration,
    tokenHash: string,
    now: Date,
  ): void {
    this.run(
      `INSERT INTO devices VALUES (?, ?, ?, ?, ?, ?, ?, 'active', ?, ?)
       ON CONFLICT DO UPDATE SET
         account_id = excluded.account_id, label = excluded.label,
         platform = excluded.platform, app_version = excluded.app_version,
         capabilities = excluded.capabilities, state = 'active',
         registered_at = excluded.registered_at, seen_at = excluded.seen_at`,
      [
        device.id,
        device.accountId,
        device.publicKey,
        label,
        platform,
        appVersion,
        JSON.stringify(capabilities),
        now.getTime(),
        now.getTime(),
      ],
    );
    this.run(`DELETE FROM sessions WHERE device_id = ? AND token_hash <> ?`, [
      device.id,
      tokenHash,
    ]);
    this.run(`UPDATE sessions SET device_id = ? WHERE token_hash = ?`, [
      device.id,
      tokenHash,
    ]);
  }

  signOut(deviceId: string): void {
    this.run(
      `UPDATE devices SET state = 'signedOut'
       WHERE id = ? AND state = 'active'`,
      [deviceId],
    );
  }

  /** Its sessions stay, so that the phone learns why it gets nothing more. */
  revoke(deviceId: string, reason: string, by: string, now: Date): void {
    this.run(`UPDATE devices SET state = 'revoked' WHERE id = ?`, [deviceId]);
    this.run(
      `INSERT INTO revocations (device_id, reason, revoked_by, revoked_at)
       VALUES (?, ?, ?, ?)`,
      [deviceId, reason, by, now.getTime()],
    );
  }

  isRevoked(deviceId: string): boolean {
    return this.device(deviceId)?.state === "revoked";
  }

  note(event: AuditEvent): void {
    this.run(
      `INSERT INTO audit_events
         (at, action, actor_id, organisation_id, target, detail)
       VALUES (?, ?, ?, ?, ?, ?)`,
      [
        event.at,
        event.action,
        event.actorId,
        event.organisationId,
        event.target,
        event.detail,
      ],
    );
  }

  auditEvents(): AuditEvent[] {
    return this.all<AuditEvent>(
      `SELECT at, action, actor_id AS actorId,
         organisation_id AS organisationId, target, detail
       FROM audit_events ORDER BY number`,
      [],
    );
  }

  private run(sql: string, values: (string | number | null)[]): void {
    this.database.prepare(sql).run(...values);
  }

  private get<T>(
    sql: string,
    values: (string | number | null)[],
  ): T | undefined {
    return this.database.prepare(sql).get(...values) as T | undefined;
  }

  private all<T>(sql: string, values: (string | number | null)[]): T[] {
    return this.database.prepare(sql).all(...values) as T[];
  }
}

const selectMemberships = `
  SELECT account_id AS accountId, organisation_id AS organisationId,
    organisations.name AS organisationName, accounts.email AS email, role, since
  FROM memberships
  JOIN organisations ON organisations.id = organisation_id
  JOIN accounts ON accounts.id = account_id`;

const selectDevices = `
  SELECT id, account_id AS accountId, public_key AS publicKey, label, platform,
    app_version AS appVersion, capabilities, state,
    registered_at AS registeredAt, seen_at AS seenAt
  FROM devices`;
