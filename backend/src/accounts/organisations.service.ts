import { Injectable } from "@nestjs/common";

import { Role, roles } from "../protocol/authorisation-snapshot";
import { hasOnly } from "../protocol/message-envelope";
import { ChangeStore } from "../sync/change-store";
import { availabilityOf } from "../sync/command-kinds";
import {
  AccountStore,
  isAdministrator,
  Membership,
  Session,
} from "./account-store";
import { readEmail, requirePassword } from "./accounts.service";
import { DeviceView, viewOf } from "./devices.service";
import { Refusal } from "./refusal";
import { hashOf, newId, newInvitationCode } from "./secrets";

export interface NewInvitation {
  /** Shown once. Whoever invites passes it on, because this server sends nothing. */
  code: string;
  expiresAt: string;
}

export type MemberView = Pick<Membership, "accountId" | "email" | "role"> & {
  since: string;
};

export type MemberDeviceView = Omit<DeviceView, "isThisDevice"> &
  Pick<Membership, "accountId" | "email">;

const invitationLifetime = 7 * 24 * 60 * 60 * 1000;

/** What an administrator does. Everybody else gets the same answer as a stranger. */
@Injectable()
export class OrganisationsService {
  constructor(
    private readonly store: AccountStore,
    private readonly changes: ChangeStore,
  ) {}

  /**
   * Only for the person who runs the server, see `new-organisation.ts`. The
   * first administrator gets an invitation like everybody else.
   */
  create(
    name: string,
    email: string,
    id = newId("org"),
    now = new Date(),
  ): { organisationId: string; invitation: NewInvitation } {
    const address = readEmail(email);
    const isName = name.trim() === name && name.length > 0 && name.length <= 80;
    if (!address || !isName || !/^org_[a-z0-9_]{1,60}$/.test(id)) {
      throw new Refusal("notValid");
    }
    return this.store.atOnce(() => {
      this.store.addOrganisation(id, name, now);
      this.store.note({
        at: now.getTime(),
        action: "organisation.created",
        actorId: null,
        organisationId: id,
        target: id,
        detail: null,
      });
      return {
        organisationId: id,
        invitation: this.add(id, address, "administrator", null, now),
      };
    });
  }

  invite(
    session: Session,
    organisationId: string,
    body: unknown,
    now = new Date(),
  ): NewInvitation {
    this.requireAdministrator(session, organisationId);
    requirePassword(session, now);
    if (!hasOnly(body, ["email", "role"])) throw new Refusal("notValid");
    const email = readEmail(body.email);
    const role = roles.find((role) => role === body.role);
    if (!email || !role) throw new Refusal("notValid");
    return this.store.atOnce(() =>
      this.add(organisationId, email, role, session.accountId, now),
    );
  }

  members(session: Session, organisationId: string): MemberView[] {
    this.requireAdministrator(session, organisationId);
    return this.store
      .membersOf(organisationId)
      .map(({ accountId, email, role, since }) => ({
        accountId,
        email,
        role,
        since: new Date(since).toISOString(),
      }));
  }

  devices(session: Session, organisationId: string): MemberDeviceView[] {
    this.requireAdministrator(session, organisationId);
    return this.store
      .membersOf(organisationId)
      .flatMap(({ accountId, email }) =>
        this.store
          .devicesOf(accountId)
          .map((device) => ({ accountId, email, ...viewOf(device) })),
      );
  }

  /**
   * The phones of the person learn it when they ask for a new authorisation, and
   * without internet when the old one ends.
   */
  remove(
    session: Session,
    organisationId: string,
    accountId: string,
    now = new Date(),
  ): void {
    this.requireAdministrator(session, organisationId);
    requirePassword(session, now);
    this.store.atOnce(() => {
      const member = this.store
        .membersOf(organisationId)
        .find((member) => member.accountId === accountId);
      if (!member) throw new Refusal("notFound");
      if (this.store.isLastAdministrator(accountId, organisationId)) {
        throw new Refusal("lastAdministrator");
      }
      this.store.removeMembership(accountId, organisationId);
      // Nobody should ask a person for help who is no member any more.
      this.changes.remove(organisationId, availabilityOf(accountId));
      this.store.note({
        at: now.getTime(),
        action: "member.removed",
        actorId: session.accountId,
        organisationId,
        target: accountId,
        detail: member.role,
      });
    });
  }

  private requireAdministrator(session: Session, organisationId: string): void {
    const isAllowed = this.store
      .membershipsOf(session.accountId)
      .some(
        (membership) =>
          membership.organisationId === organisationId &&
          isAdministrator(membership),
      );
    if (!isAllowed) throw new Refusal("notAllowed");
  }

  private add(
    organisationId: string,
    email: string,
    role: Role,
    actorId: string | null,
    now: Date,
  ): NewInvitation {
    const code = newInvitationCode();
    const expiresAt = now.getTime() + invitationLifetime;
    this.store.addInvitation(hashOf(code), {
      organisationId,
      email,
      role,
      expiresAt,
    });
    this.store.note({
      at: now.getTime(),
      action: "invitation.created",
      actorId,
      organisationId,
      // Not the address, because the person may never answer.
      target: organisationId,
      detail: role,
    });
    return { code, expiresAt: new Date(expiresAt).toISOString() };
  }
}
