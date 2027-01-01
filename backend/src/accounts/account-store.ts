import { Injectable } from "@nestjs/common";

import { Role } from "../protocol/authorisation-snapshot";
import { DeviceRegistration } from "../protocol/device-registration";
import { SqliteFile } from "../storage/sqlite-file";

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

  /** The areas that the person is limited to. None means everywhere. */
  regionIds: string[];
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
  | "member.regionsChanged"
  | "member.removed"
  | "account.created"
  | "account.signedIn"
  | "account.signInRefused"
  | "device.registered"
  | "device.signedOut"
  | "device.revoked"
  | "authorisation.issued"
  | "record.published"
  | "record.removed"
  | "command.accepted"
  | "command.refused";

export interface AuditEvent {
  at: number;
  action: AuditAction;

  /** Null when it was done on the server itself. */
  actorId: string | null;
  organisationId: string | null;
  target: string;
  detail: string | null;

  /** The phone that sent a command. */
  deviceId?: string | null;

  /** The number that the phone knows the command by. */
  correlationId?: string | null;
}

/**
 * Who may do what, on the disk of this server. It is another file than the one
 * with the reports, because it holds addresses of people.
 */
@Injectable()
export class AccountStore {
  constructor(private readonly file: SqliteFile) {
    file.create(`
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
        region_ids TEXT NOT NULL DEFAULT '[]',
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

      -- Who blocked it, and why. Phones learn only that it is blocked.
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
        detail TEXT,
        device_id TEXT,
        correlation_id TEXT
      ) STRICT;
      CREATE INDEX IF NOT EXISTS refused_commands ON audit_events (device_id, at)
        WHERE action = 'command.refused';
      CREATE TRIGGER IF NOT EXISTS audit_is_never_changed
        BEFORE UPDATE ON audit_events
        BEGIN SELECT RAISE(ABORT, 'Audit events never change.'); END;
      CREATE TRIGGER IF NOT EXISTS audit_is_never_deleted
        BEFORE DELETE ON audit_events
        BEGIN SELECT RAISE(ABORT, 'Audit events never change.'); END;
    `);
  }

  close(): void {
    this.file.close();
  }

  /** Keeps all of it or nothing. */
  atOnce<T>(work: () => T): T {
    return this.file.atOnce(work);
  }

  addOrganisation(id: string, name: string, now: Date): void {
    this.file.run(`INSERT INTO organisations VALUES (?, ?, ?)`, [
      id,
      name,
      now.getTime(),
    ]);
  }

  hasOrganisation(id: string): boolean {
    return (
      this.file.get(`SELECT 1 FROM organisations WHERE id = ?`, [id]) !==
      undefined
    );
  }

  addAccount({ id, email, password }: Account, now: Date): void {
    this.file.run(`INSERT INTO accounts VALUES (?, ?, ?, ?)`, [
      id,
      email,
      password,
      now.getTime(),
    ]);
  }

  accountWith(email: string): Account | undefined {
    return this.file.get<Account>(
      `SELECT id, email, password FROM accounts WHERE email = ?`,
      [email],
    );
  }

  account(id: string): Account | undefined {
    return this.file.get<Account>(
      `SELECT id, email, password FROM accounts WHERE id = ?`,
      [id],
    );
  }

  /** Another role replaces the one before. The areas stay. */
  setMembership(
    accountId: string,
    organisationId: string,
    role: Role,
    now: Date,
  ): void {
    this.file.run(
      `INSERT INTO memberships (account_id, organisation_id, role, since)
       VALUES (?, ?, ?, ?)
       ON CONFLICT DO UPDATE SET role = excluded.role`,
      [accountId, organisationId, role, now.getTime()],
    );
  }

  setRegions(
    accountId: string,
    organisationId: string,
    regionIds: string[],
  ): void {
    this.file.run(
      `UPDATE memberships SET region_ids = ?
       WHERE account_id = ? AND organisation_id = ?`,
      [JSON.stringify(regionIds), accountId, organisationId],
    );
  }

  removeMembership(accountId: string, organisationId: string): void {
    this.file.run(
      `DELETE FROM memberships WHERE account_id = ? AND organisation_id = ?`,
      [accountId, organisationId],
    );
  }

  membershipsOf(accountId: string): Membership[] {
    return this.memberships(
      "WHERE account_id = ? ORDER BY organisation_id",
      accountId,
    );
  }

  membersOf(organisationId: string): Membership[] {
    return this.memberships(
      "WHERE organisation_id = ? ORDER BY email",
      organisationId,
    );
  }

  private memberships(which: string, id: string): Membership[] {
    return this.file
      .all<Omit<Membership, "regionIds"> & { regionIds: string }>(
        `${selectMemberships} ${which}`,
        [id],
      )
      .map((membership) => ({
        ...membership,
        regionIds: JSON.parse(membership.regionIds) as string[],
      }));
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
    this.file.run(`INSERT OR REPLACE INTO invitations VALUES (?, ?, ?, ?, ?)`, [
      organisationId,
      email,
      role,
      codeHash,
      expiresAt,
    ]);
  }

  invitation(codeHash: string): Invitation | undefined {
    return this.file.get<Invitation>(
      `SELECT organisation_id AS organisationId, email, role,
         expires_at AS expiresAt
       FROM invitations WHERE code_hash = ?`,
      [codeHash],
    );
  }

  removeInvitation(codeHash: string): void {
    this.file.run(`DELETE FROM invitations WHERE code_hash = ?`, [codeHash]);
  }

  addSession(
    session: Pick<Session, "tokenHash" | "accountId">,
    now: Date,
  ): void {
    const time = now.getTime();
    this.file.run(
      `INSERT INTO sessions VALUES (?, ?, NULL, ?, ?, ?, NULL, NULL)`,
      [session.tokenHash, session.accountId, time, time, time],
    );
  }

  session(tokenHash: string): Session | undefined {
    return this.file.get<Session>(
      `SELECT token_hash AS tokenHash, account_id AS accountId,
         device_id AS deviceId, created_at AS createdAt, used_at AS usedAt,
         password_at AS passwordAt, challenge_hash AS challengeHash,
         challenge_until AS challengeUntil
       FROM sessions WHERE token_hash = ?`,
      [tokenHash],
    );
  }

  noteUse(session: Session, now: Date): void {
    this.file.run(`UPDATE sessions SET used_at = ? WHERE token_hash = ?`, [
      now.getTime(),
      session.tokenHash,
    ]);
    if (session.deviceId === null) return;
    this.file.run(`UPDATE devices SET seen_at = ? WHERE id = ?`, [
      now.getTime(),
      session.deviceId,
    ]);
  }

  notePassword(tokenHash: string, now: Date): void {
    this.file.run(`UPDATE sessions SET password_at = ? WHERE token_hash = ?`, [
      now.getTime(),
      tokenHash,
    ]);
  }

  /** Null ends the challenge, because each one counts once. */
  setChallenge(
    tokenHash: string,
    challenge: { hash: string; until: number } | null,
  ): void {
    this.file.run(
      `UPDATE sessions SET challenge_hash = ?, challenge_until = ?
       WHERE token_hash = ?`,
      [challenge?.hash ?? null, challenge?.until ?? null, tokenHash],
    );
  }

  removeSession(tokenHash: string): void {
    this.file.run(`DELETE FROM sessions WHERE token_hash = ?`, [tokenHash]);
  }

  removeOldSessions(before: { created: number; used: number }): void {
    this.file.run(`DELETE FROM sessions WHERE created_at < ? OR used_at < ?`, [
      before.created,
      before.used,
    ]);
  }

  device(id: string): Device | undefined {
    return this.file.get<Device>(`${selectDevices} WHERE id = ?`, [id]);
  }

  devicesOf(accountId: string): Device[] {
    return this.file.all<Device>(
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
    this.file.run(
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
    this.file.run(
      `DELETE FROM sessions WHERE device_id = ? AND token_hash <> ?`,
      [device.id, tokenHash],
    );
    this.file.run(`UPDATE sessions SET device_id = ? WHERE token_hash = ?`, [
      device.id,
      tokenHash,
    ]);
  }

  signOut(deviceId: string): void {
    this.file.run(
      `UPDATE devices SET state = 'signedOut'
       WHERE id = ? AND state = 'active'`,
      [deviceId],
    );
  }

  /** Its sessions stay, so that the phone learns why it gets nothing more. */
  revoke(deviceId: string, reason: string, by: string, now: Date): void {
    this.file.run(`UPDATE devices SET state = 'revoked' WHERE id = ?`, [
      deviceId,
    ]);
    this.file.run(
      `INSERT INTO revocations (device_id, reason, revoked_by, revoked_at)
       VALUES (?, ?, ?, ?)`,
      [deviceId, reason, by, now.getTime()],
    );
  }

  isRevoked(deviceId: string): boolean {
    return this.device(deviceId)?.state === "revoked";
  }

  note(event: AuditEvent): void {
    this.file.run(
      `INSERT INTO audit_events
         (at, action, actor_id, organisation_id, target, detail, device_id,
          correlation_id)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
      [
        event.at,
        event.action,
        event.actorId,
        event.organisationId,
        event.target,
        event.detail,
        event.deviceId ?? null,
        event.correlationId ?? null,
      ],
    );
  }

  /** How many commands of a phone were refused and written down since then. */
  refusedSince(deviceId: string, time: number): number {
    return (
      this.file.get<{ count: number }>(
        `SELECT count(*) AS count FROM audit_events
         WHERE action = 'command.refused' AND device_id = ? AND at > ?`,
        [deviceId, time],
      )?.count ?? 0
    );
  }

  auditEvents(): AuditEvent[] {
    return this.file.all<AuditEvent>(
      `SELECT at, action, actor_id AS actorId,
         organisation_id AS organisationId, target, detail,
         device_id AS deviceId, correlation_id AS correlationId
       FROM audit_events ORDER BY number`,
    );
  }
}

const selectMemberships = `
  SELECT account_id AS accountId, organisation_id AS organisationId,
    organisations.name AS organisationName, accounts.email AS email, role, since,
    region_ids AS regionIds
  FROM memberships
  JOIN organisations ON organisations.id = organisation_id
  JOIN accounts ON accounts.id = account_id`;

const selectDevices = `
  SELECT id, account_id AS accountId, public_key AS publicKey, label, platform,
    app_version AS appVersion, capabilities, state,
    registered_at AS registeredAt, seen_at AS seenAt
  FROM devices`;
