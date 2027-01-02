import { Injectable } from "@nestjs/common";

import { Role, roles } from "../protocol/authorisation-snapshot";
import { hasOnly } from "../protocol/message-envelope";
import { ChangeStore } from "../sync/change-store";
import { availabilityOf, inArea } from "../sync/command-kinds";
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

export type MemberView = Pick<
  Membership,
  "accountId" | "email" | "role" | "regionIds"
> & { since: string };

export type MemberDeviceView = Omit<DeviceView, "isThisDevice"> &
  Pick<Membership, "accountId" | "email">;

const invitationLifetime = 7 * 24 * 60 * 60 * 1000;
export const mostRegions = 20;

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
      .map(({ accountId, email, role, regionIds, since }) => ({
        accountId,
        email,
        role,
        regionIds,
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

  /** Limits a member to areas, or to none. The phones learn it as below. */
  setRegions(
    session: Session,
    organisationId: string,
    accountId: string,
    body: unknown,
    now = new Date(),
  ): void {
    this.requireAdministrator(session, organisationId);
    requirePassword(session, now);
    const regionIds = hasOnly(body, ["regionIds"])
      ? readRegions(body.regionIds)
      : null;
    if (!regionIds) throw new Refusal("notValid");
    this.store.atOnce(() => {
      const member = this.memberOf(organisationId, accountId);
      this.store.setRegions(accountId, organisationId, regionIds);
      // Nobody speaks for an area that is not theirs any more.
      const stays = availabilitiesOf({ accountId, regionIds });
      for (const subject of availabilitiesOf(member)) {
        if (!stays.includes(subject)) {
          this.changes.remove(organisationId, subject);
        }
      }
      // Without areas, a member reads everything again.
      if (regionIds.length > 0) {
        this.changes.removeFor(organisationId, accountId, regionIds);
      }
      this.store.note({
        at: now.getTime(),
        action: "member.regionsChanged",
        actorId: session.accountId,
        organisationId,
        target: accountId,
        detail: regionIds.join(" "),
      });
    });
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
      const member = this.memberOf(organisationId, accountId);
      if (this.store.isLastAdministrator(accountId, organisationId)) {
        throw new Refusal("lastAdministrator");
      }
      this.store.removeMembership(accountId, organisationId);
      // Nobody should ask a person for help who is no member any more.
      for (const subject of availabilitiesOf(member)) {
        this.changes.remove(organisationId, subject);
      }
      this.changes.removeFor(organisationId, accountId);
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

  private memberOf(organisationId: string, accountId: string): Membership {
    const member = this.store
      .membersOf(organisationId)
      .find((member) => member.accountId === accountId);
    if (!member) throw new Refusal("notFound");
    return member;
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

/** What the person can have said about when they can help. */
function availabilitiesOf({
  accountId,
  regionIds,
}: Pick<Membership, "accountId" | "regionIds">): string[] {
  return regionIds.length === 0
    ? [availabilityOf(accountId)]
    : regionIds.map((regionId) => inArea(availabilityOf(accountId), regionId));
}

/** In one order, so that the same areas are always the same. */
function readRegions(value: unknown): string[] | null {
  return Array.isArray(value) &&
    value.length <= mostRegions &&
    new Set(value).size === value.length &&
    value.every(
      (regionId): regionId is string =>
        typeof regionId === "string" &&
        /^region_[a-z0-9_]{1,60}$/.test(regionId),
    )
    ? value.sort()
    : null;
}
