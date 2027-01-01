import { SignatureMetadata } from "./message-envelope";

/** What somebody may do for an organisation, from less to more. */
export const roles = [
  "volunteer",
  "responder",
  "coordinator",
  "administrator",
] as const;
export type Role = (typeof roles)[number];

export interface RoleGrant {
  organisationId: string;
  organisationName: string;
  role: Role;

  /** The areas that the person is limited to. None means everywhere. */
  regionIds: string[];

  /** A role never lasts longer than this, also when the phone is offline. */
  expiresAt: string;
}

/**
 * What a phone may do without internet, signed by the server. It is worth
 * nothing on another phone, and nothing after its time.
 */
export interface AuthorisationSnapshot {
  type: typeof snapshotType;
  snapshotId: string;
  deviceId: string;
  accountId: string;

  /** Practice and real use never mix. */
  exercise: boolean;
  issuedAt: string;

  /** Until then the phone should ask for a new one. */
  expiresAt: string;

  /** Without internet, the old one still counts until then. */
  graceEndsAt: string;
  grants: RoleGrant[];
}

export interface SignedAuthorisationSnapshot {
  snapshot: AuthorisationSnapshot;
  signature: SignatureMetadata;
}

export const snapshotType = "authorisation.snapshot.v1";
export const snapshotLifetime = 24 * 60 * 60 * 1000;
