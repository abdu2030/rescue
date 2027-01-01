import { Injectable } from "@nestjs/common";

import {
  AuthorisationSnapshot,
  SignedAuthorisationSnapshot,
  snapshotLifetime,
  snapshotType,
} from "../protocol/authorisation-snapshot";
import { readDeviceRegistration } from "../protocol/device-registration";
import { hasOnly, signerOf } from "../protocol/message-envelope";
import { PublicRecords } from "../public-records/public-records.service";
import { ServerIdentity } from "../server-identity/server-identity";
import { AccountStore, Device, DeviceState, Session } from "./account-store";
import { requirePassword } from "./accounts.service";
import { Refusal } from "./refusal";
import { hashOf, newId, newSecret } from "./secrets";

/** What the person sees of a phone. */
export interface DeviceView {
  deviceId: string;
  label: string;
  platform: string;
  appVersion: string;
  state: DeviceState;
  registeredAt: string;

  /** To the minute. */
  seenAt: string;
  isThisDevice: boolean;
}

export interface DeviceRules {
  /** Practice and real use never mix. */
  isExercise: boolean;

  /** How long a phone without internet goes on after its authorisation ended. */
  offlineGrace: number;
}

export const revocationReasons = ["lost", "stolen", "replaced"] as const;
const challengeLifetime = 5 * 60 * 1000;
export const mostDevices = 10;

/** The phones of people, and what each of them may do without internet. */
@Injectable()
export class DevicesService {
  constructor(
    private readonly store: AccountStore,
    private readonly identity: ServerIdentity,
    private readonly records: PublicRecords,
    private readonly rules: DeviceRules,
  ) {}

  /** The phone has to sign it, so an old registration is worth nothing. */
  challenge(session: Session, now = new Date()): { challenge: string } {
    const challenge = newSecret();
    this.store.setChallenge(session.tokenHash, {
      hash: hashOf(challenge),
      until: now.getTime() + challengeLifetime,
    });
    return { challenge };
  }

  register(
    session: Session,
    body: unknown,
    now = new Date(),
  ): SignedAuthorisationSnapshot {
    const signed = readDeviceRegistration(body);
    if (!signed) throw new Refusal("notValid");
    const { registration, signature } = signed;
    const { accountId, tokenHash } = session;

    const isLast =
      session.challengeHash === hashOf(registration.challenge) &&
      now.getTime() < (session.challengeUntil ?? 0);
    // Used up before anything else, whatever comes of it.
    this.store.setChallenge(tokenHash, null);
    const deviceId = isLast ? signerOf(registration, signature) : null;
    if (!deviceId) throw new Refusal("notProven");

    return this.store.atOnce(() => {
      const known = this.store.device(deviceId);
      if (known?.state === "revoked") throw new Refusal("deviceRevoked");
      if (known?.state === "active" && known.accountId !== accountId) {
        // Otherwise a thief could take the phone out of the list of its owner.
        throw new Refusal("otherAccount");
      }
      const others = this.store
        .devicesOf(accountId)
        .filter(({ id, state }) => id !== deviceId && state === "active");
      if (others.length >= mostDevices) throw new Refusal("tooManyDevices");

      this.store.register(
        { id: deviceId, accountId, publicKey: signature.publicKey },
        registration,
        tokenHash,
        now,
      );
      this.note("device.registered", session, deviceId, now);
      return this.snapshotFor(accountId, deviceId, now);
    });
  }

  list(session: Session): DeviceView[] {
    return this.store.devicesOf(session.accountId).map((device) => ({
      ...viewOf(device),
      isThisDevice: device.id === session.deviceId,
    }));
  }

  authorisation(
    session: Session,
    now = new Date(),
  ): SignedAuthorisationSnapshot {
    const { accountId, deviceId } = session;
    if (deviceId === null) throw new Refusal("notRegistered");
    return this.store.atOnce(() => {
      this.note("authorisation.issued", session, deviceId, now);
      return this.snapshotFor(accountId, deviceId, now);
    });
  }

  /**
   * Withdraws a phone for good. Only its owner may, and an administrator of an
   * organisation that the owner belongs to. For everybody else it does not exist.
   * All other phones learn that it is blocked, and neither whose it was nor why.
   */
  revoke(
    session: Session,
    deviceId: string,
    body: unknown,
    now = new Date(),
  ): void {
    if (!hasOnly(body, ["reason"])) throw new Refusal("notValid");
    const reason = revocationReasons.find((reason) => reason === body.reason);
    if (!reason) throw new Refusal("notValid");
    const device = this.store.device(deviceId);
    if (!device || !this.mayRevoke(session, device)) {
      throw new Refusal("notFound");
    }
    requirePassword(session, now);
    if (device.state === "revoked") return;
    this.store.atOnce(() => {
      this.store.revoke(deviceId, reason, session.accountId, now);
      this.records.tellRevoked(deviceId, now);
      this.note("device.revoked", session, deviceId, now, reason);
    });
  }

  private mayRevoke({ accountId }: Session, device: Device): boolean {
    if (device.accountId === accountId) return true;
    const owned = this.store
      .membershipsOf(device.accountId)
      .map(({ organisationId }) => organisationId);
    return this.store
      .membershipsOf(accountId)
      .some(
        ({ organisationId, role }) =>
          role === "administrator" && owned.includes(organisationId),
      );
  }

  private snapshotFor(
    accountId: string,
    deviceId: string,
    now: Date,
  ): SignedAuthorisationSnapshot {
    const expiresAt = now.getTime() + snapshotLifetime;
    const graceEndsAt = new Date(
      expiresAt + this.rules.offlineGrace,
    ).toISOString();
    const snapshot: AuthorisationSnapshot = {
      type: snapshotType,
      snapshotId: newId("snap"),
      deviceId,
      accountId,
      exercise: this.rules.isExercise,
      issuedAt: now.toISOString(),
      expiresAt: new Date(expiresAt).toISOString(),
      graceEndsAt,
      grants: this.store
        .membershipsOf(accountId)
        .map(({ organisationId, organisationName, role, regionIds }) => ({
          organisationId,
          organisationName,
          role,
          regionIds,
          expiresAt: graceEndsAt,
        })),
    };
    return { snapshot, signature: this.identity.signatureOf(snapshot) };
  }

  private note(
    action: "device.registered" | "device.revoked" | "authorisation.issued",
    { accountId }: Session,
    deviceId: string,
    now: Date,
    detail: string | null = null,
  ): void {
    this.store.note({
      at: now.getTime(),
      action,
      actorId: accountId,
      organisationId: null,
      target: deviceId,
      detail,
    });
  }
}

export function viewOf(device: Device): Omit<DeviceView, "isThisDevice"> {
  return {
    deviceId: device.id,
    label: device.label,
    platform: device.platform,
    appVersion: device.appVersion,
    state: device.state,
    registeredAt: new Date(device.registeredAt).toISOString(),
    seenAt: new Date(device.seenAt).toISOString(),
  };
}
