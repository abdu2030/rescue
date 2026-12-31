import { Injectable, OnApplicationShutdown } from "@nestjs/common";

import { hasOnly } from "../protocol/message-envelope";
import { Account, AccountStore, Session } from "./account-store";
import {
  hashPassword,
  isPassword,
  isStrongEnough,
  longestPassword,
} from "./passwords";
import { Refusal } from "./refusal";
import { hashOf, newId, newSecret, readInvitationCode } from "./secrets";
import { SignInLimits } from "./sign-in-limits";

/** The only time when the secret of a session leaves this server. */
export interface NewSession {
  session: string;
  accountId: string;
}

const minute = 60 * 1000;
const hour = 60 * minute;
const day = 24 * hour;

/** How long somebody stays signed in. */
export const sessionLimits = {
  /** On a phone that proved its key. */
  onDevice: { unused: 30 * day, atMost: 90 * day },
  /** In a browser, or before the phone is registered. */
  elsewhere: { unused: hour, atMost: 12 * hour },
  /** How long the password counts for inviting, removing, and withdrawing. */
  password: 10 * minute,
} as const;

/**
 * People with an account. Nobody gets one without an invitation of an
 * organisation, and nobody needs one for an SOS or a report.
 */
@Injectable()
export class AccountsService implements OnApplicationShutdown {
  private readonly limits = new SignInLimits();

  constructor(private readonly store: AccountStore) {}

  onApplicationShutdown(): void {
    this.store.close();
  }

  /** Makes an account, or adds an organisation to the one that exists. */
  async join(body: unknown, now = new Date()): Promise<NewSession> {
    const { email, password, invitation } = readJoin(body);
    const code = readInvitationCode(invitation);
    const codeHash = code && hashOf(code);
    const isOpen = (): boolean => {
      const open = codeHash ? this.store.invitation(codeHash) : undefined;
      return open?.email === email && open.expiresAt > now.getTime();
    };
    if (!codeHash || !isOpen()) throw new Refusal("wrongInvitation");

    const known = this.store.accountWith(email);
    if (known) await this.check(known, email, password, now);
    else if (!isStrongEnough(password, email)) {
      throw new Refusal("weakPassword");
    }
    const account = known ?? {
      id: newId("acc"),
      email,
      password: await hashPassword(password),
    };

    return this.store.atOnce(() => {
      // Somebody could have used the code while the password was calculated.
      const open = this.store.invitation(codeHash);
      if (!open || !isOpen()) throw new Refusal("wrongInvitation");
      const { organisationId, role } = open;
      if (
        role !== "administrator" &&
        this.store.isLastAdministrator(account.id, organisationId)
      ) {
        throw new Refusal("lastAdministrator");
      }
      if (!known) {
        this.store.addAccount(account, now);
        this.note("account.created", account.id, now);
      }
      this.store.removeInvitation(codeHash);
      this.store.setMembership(account.id, organisationId, role, now);
      this.store.note({
        at: now.getTime(),
        action: "invitation.accepted",
        actorId: account.id,
        organisationId,
        target: account.id,
        detail: role,
      });
      return this.begin(account.id, now);
    });
  }

  async signIn(body: unknown, now = new Date()): Promise<NewSession> {
    const { email, password } = readCredentials(body);
    const account = await this.check(
      this.store.accountWith(email),
      email,
      password,
      now,
    );
    return this.store.atOnce(() => {
      this.note("account.signedIn", account.id, now);
      return this.begin(account.id, now);
    });
  }

  /** The password again, before something important. */
  async confirm(
    session: Session,
    body: unknown,
    now = new Date(),
  ): Promise<void> {
    if (!hasOnly(body, ["password"]) || !isPasswordText(body.password)) {
      throw new Refusal("notValid");
    }
    const account = this.store.account(session.accountId);
    await this.check(account, account?.email ?? "", body.password, now);
    this.store.notePassword(session.tokenHash, now);
  }

  signOut(session: Session, now = new Date()): void {
    this.store.atOnce(() => {
      this.store.removeSession(session.tokenHash);
      if (session.deviceId === null) return;
      this.store.signOut(session.deviceId);
      this.store.note({
        at: now.getTime(),
        action: "device.signedOut",
        actorId: session.accountId,
        organisationId: null,
        target: session.deviceId,
        detail: null,
      });
    });
  }

  /** Throws unless the secret belongs to somebody who is signed in. */
  sessionOf(token: string | undefined, now = new Date()): Session {
    const session = token && this.store.session(hashOf(token));
    if (!session || !isAlive(session, now)) throw new Refusal("signInNeeded");
    if (session.deviceId !== null && this.store.isRevoked(session.deviceId)) {
      throw new Refusal("deviceRevoked");
    }
    // To the minute is enough, and saves the disk.
    if (now.getTime() - session.usedAt >= minute) {
      this.store.noteUse(session, now);
    }
    return session;
  }

  private begin(accountId: string, now: Date): NewSession {
    const session = newSecret();
    const { onDevice } = sessionLimits;
    this.store.removeOldSessions({
      created: now.getTime() - onDevice.atMost,
      used: now.getTime() - onDevice.unused,
    });
    this.store.addSession({ tokenHash: hashOf(session), accountId }, now);
    return { session, accountId };
  }

  private async check(
    account: Account | undefined,
    email: string,
    password: string,
    now: Date,
  ): Promise<Account> {
    const wait = this.limits.take(email, now);
    if (wait > 0) throw new Refusal("busy", wait);
    const isRight = await isPassword(password, account?.password);
    if (!account || !isRight) {
      // An address without an account is not written down. It could be anybody's.
      if (account) this.note("account.signInRefused", account.id, now);
      throw new Refusal("wrongCredentials");
    }
    this.limits.forget(email);
    return account;
  }

  private note(
    action: "account.created" | "account.signedIn" | "account.signInRefused",
    accountId: string,
    now: Date,
  ): void {
    this.store.note({
      at: now.getTime(),
      action,
      actorId: action === "account.signInRefused" ? null : accountId,
      organisationId: null,
      target: accountId,
      detail: null,
    });
  }
}

/** Throws when the password was typed too long ago. */
export function requirePassword(session: Session, now: Date): void {
  if (now.getTime() - session.passwordAt >= sessionLimits.password) {
    throw new Refusal("passwordNeeded");
  }
}

/** Null for everything that is no address. */
export function readEmail(value: unknown): string | null {
  if (typeof value !== "string" || value.length > 254) return null;
  const email = value.trim().normalize("NFC").toLowerCase();
  return /^[^\s@]+@[^\s@.]+(\.[^\s@.]+)+$/.test(email) ? email : null;
}

function readCredentials(body: unknown): { email: string; password: string } {
  if (hasOnly(body, ["email", "password"])) {
    const email = readEmail(body.email);
    if (email && isPasswordText(body.password)) {
      return { email, password: body.password };
    }
  }
  throw new Refusal("notValid");
}

function readJoin(body: unknown): {
  email: string;
  password: string;
  invitation: string;
} {
  if (!hasOnly(body, ["email", "password", "invitation"])) {
    throw new Refusal("notValid");
  }
  const { invitation, ...credentials } = body;
  if (typeof invitation !== "string" || invitation.length > 40) {
    throw new Refusal("notValid");
  }
  return { ...readCredentials(credentials), invitation };
}

/** Too short ones are only refused for a new account. */
function isPasswordText(value: unknown): value is string {
  return (
    typeof value === "string" &&
    value.length > 0 &&
    // One sign can take two places in a text.
    value.length <= longestPassword * 2
  );
}

function isAlive(session: Session, now: Date): boolean {
  const { unused, atMost } =
    session.deviceId === null
      ? sessionLimits.elsewhere
      : sessionLimits.onDevice;
  const time = now.getTime();
  return time - session.usedAt < unused && time - session.createdAt < atMost;
}
