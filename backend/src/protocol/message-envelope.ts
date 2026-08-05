import { createHash } from "node:crypto";

export const messageEnvelopeSchemaVersion = "rescuemesh.message-envelope.v1";
export const payloadCanonicalization = "json-c14n-v1";

export const priorities = ["critical", "urgent", "normal", "low"] as const;
export type MessagePriority = (typeof priorities)[number];

export const audienceTypes = [
  "public",
  "guest",
  "organisation",
  "incident",
  "device",
] as const;
export type AudienceType = (typeof audienceTypes)[number];

export const encryptionModes = [
  "none",
  "xchacha20-poly1305",
  "aes-256-gcm",
] as const;
export type EncryptionMode = (typeof encryptionModes)[number];

export const receiptStates = [
  "draft",
  "queued",
  "relayed",
  "received",
  "acknowledged",
  "verified",
  "expired",
  "rejected",
  "failed",
] as const;
export type ReceiptState = (typeof receiptStates)[number];

export interface LogicalClock {
  nodeId: string;
  counter: number;
  sessionId?: string;
}

export interface MessageAudience {
  type: AudienceType;
  organisationId?: string;
  incidentId?: string;
  regionId?: string;
  roles?: string[];
  deviceId?: string;
}

export interface PayloadHash {
  algorithm: "sha-256";
  canonicalization: typeof payloadCanonicalization;
  value: string;
}

export interface SignatureMetadata {
  algorithm: "ed25519";
  keyId: string;
  value: string;
  signedFields: string[];
}

export interface EncryptionRecipient {
  type: "organisation" | "role" | "device" | "guest";
  id: string;
}

export interface EncryptionMetadata {
  mode: EncryptionMode;
  keyId?: string;
  nonce?: string;
  recipients?: EncryptionRecipient[];
}

export interface ReceiptMetadata {
  state: ReceiptState;
  updatedAt: string;
  byNodeId?: string;
  evidenceId?: string;
}

export interface MessageEnvelope {
  schemaVersion: typeof messageEnvelopeSchemaVersion;
  envelopeId: string;
  messageId: string;
  createdAt: string;
  expiresAt: string;
  logicalClock: LogicalClock;
  priority: MessagePriority;
  audience: MessageAudience;
  hopLimit: number;
  payloadType: string;
  payloadHash: PayloadHash;
  signature: SignatureMetadata;
  encryption: EncryptionMetadata;
  receipt: ReceiptMetadata;
}

const terminalReceiptStates = new Set<ReceiptState>(["expired", "rejected"]);

const allowedReceiptTransitions: Readonly<
  Record<ReceiptState, readonly ReceiptState[]>
> = {
  draft: ["queued"],
  queued: ["relayed", "expired", "failed", "rejected"],
  relayed: ["received", "acknowledged", "expired", "failed"],
  received: ["acknowledged", "rejected", "expired"],
  acknowledged: ["verified", "expired"],
  verified: ["expired"],
  expired: [],
  rejected: [],
  failed: ["queued", "expired"],
};

export function canonicalizeJson(value: unknown): string {
  if (value === null) return "null";

  if (typeof value === "string") return JSON.stringify(value);

  if (typeof value === "number") {
    if (!Number.isFinite(value)) {
      throw new Error("Cannot canonicalize non-finite numbers.");
    }

    return JSON.stringify(value);
  }

  if (typeof value === "boolean") return value ? "true" : "false";

  if (Array.isArray(value)) {
    return `[${value.map((item) => canonicalizeJson(item)).join(",")}]`;
  }

  if (typeof value === "object") {
    const record = value as Record<string, unknown>;
    const keys = Object.keys(record).sort();
    const fields = keys.map((key) => {
      const encodedKey = JSON.stringify(key);
      return `${encodedKey}:${canonicalizeJson(record[key])}`;
    });

    return `{${fields.join(",")}}`;
  }

  throw new Error(`Unsupported JSON value type: ${typeof value}.`);
}

export function sha256Base64Url(value: string): string {
  return createHash("sha256").update(value, "utf8").digest("base64url");
}

export function payloadHashFor(payload: unknown): PayloadHash {
  return {
    algorithm: "sha-256",
    canonicalization: payloadCanonicalization,
    value: sha256Base64Url(canonicalizeJson(payload)),
  };
}

export function validateMessageEnvelope(envelope: unknown): string[] {
  const failures: string[] = [];

  if (!isRecord(envelope)) return ["envelope must be an object."];

  requireString(envelope, "schemaVersion", failures);
  if (envelope.schemaVersion !== messageEnvelopeSchemaVersion) {
    failures.push(`schemaVersion must be ${messageEnvelopeSchemaVersion}.`);
  }

  requireString(envelope, "envelopeId", failures);
  requireString(envelope, "messageId", failures);
  requireIsoDate(envelope, "createdAt", failures);
  requireIsoDate(envelope, "expiresAt", failures);
  requireString(envelope, "payloadType", failures);
  requireIntegerRange(envelope, "hopLimit", 0, 32, failures);

  validateLogicalClock(envelope.logicalClock, failures);
  validatePriority(envelope.priority, failures);
  validateAudience(envelope.audience, failures);
  validatePayloadHash(envelope.payloadHash, failures);
  validateSignature(envelope.signature, failures);
  validateEncryption(envelope.encryption, envelope.audience, failures);
  validateReceipt(envelope.receipt, failures);

  if (isIsoDate(envelope.createdAt) && isIsoDate(envelope.expiresAt)) {
    if (Date.parse(envelope.expiresAt) <= Date.parse(envelope.createdAt)) {
      failures.push("expiresAt must be after createdAt.");
    }
  }

  return failures;
}

export function isTerminalReceiptState(state: ReceiptState): boolean {
  return terminalReceiptStates.has(state);
}

export function canTransitionReceiptState(
  from: ReceiptState,
  to: ReceiptState,
): boolean {
  return allowedReceiptTransitions[from].includes(to);
}

export function assertPayloadMatchesHash(
  payload: unknown,
  envelope: MessageEnvelope,
): void {
  const expected = payloadHashFor(payload);
  if (envelope.payloadHash.value !== expected.value) {
    throw new Error(
      `payload hash mismatch: expected ${expected.value}, got ${envelope.payloadHash.value}.`,
    );
  }
}

function validateLogicalClock(value: unknown, failures: string[]): void {
  if (!isRecord(value)) {
    failures.push("logicalClock must be an object.");
    return;
  }

  requireString(value, "nodeId", failures, "logicalClock.nodeId");
  requireIntegerRange(
    value,
    "counter",
    0,
    Number.MAX_SAFE_INTEGER,
    failures,
    "logicalClock.counter",
  );
  if ("sessionId" in value)
    requireString(value, "sessionId", failures, "logicalClock.sessionId");
}

function validatePriority(value: unknown, failures: string[]): void {
  if (!priorities.includes(value as MessagePriority)) {
    failures.push(`priority must be one of ${priorities.join(", ")}.`);
  }
}

function validateAudience(value: unknown, failures: string[]): void {
  if (!isRecord(value)) {
    failures.push("audience must be an object.");
    return;
  }

  if (!audienceTypes.includes(value.type as AudienceType)) {
    failures.push(`audience.type must be one of ${audienceTypes.join(", ")}.`);
  }

  if (
    value.type === "organisation" &&
    typeof value.organisationId !== "string"
  ) {
    failures.push(
      "audience.organisationId is required for organisation audiences.",
    );
  }

  if (value.type === "incident" && typeof value.incidentId !== "string") {
    failures.push("audience.incidentId is required for incident audiences.");
  }

  if (value.type === "device" && typeof value.deviceId !== "string") {
    failures.push("audience.deviceId is required for device audiences.");
  }

  if ("roles" in value && !isStringArray(value.roles)) {
    failures.push("audience.roles must be an array of strings.");
  }
}

function validatePayloadHash(value: unknown, failures: string[]): void {
  if (!isRecord(value)) {
    failures.push("payloadHash must be an object.");
    return;
  }

  if (value.algorithm !== "sha-256")
    failures.push("payloadHash.algorithm must be sha-256.");
  if (value.canonicalization !== payloadCanonicalization) {
    failures.push(
      `payloadHash.canonicalization must be ${payloadCanonicalization}.`,
    );
  }
  requireBase64Url(value, "value", failures, "payloadHash.value");
}

function validateSignature(value: unknown, failures: string[]): void {
  if (!isRecord(value)) {
    failures.push("signature must be an object.");
    return;
  }

  if (value.algorithm !== "ed25519")
    failures.push("signature.algorithm must be ed25519.");
  requireString(value, "keyId", failures, "signature.keyId");
  requireBase64Url(value, "value", failures, "signature.value");
  if (!isStringArray(value.signedFields) || value.signedFields.length === 0) {
    failures.push(
      "signature.signedFields must be a non-empty array of strings.",
    );
  }
}

function validateEncryption(
  value: unknown,
  audience: unknown,
  failures: string[],
): void {
  if (!isRecord(value)) {
    failures.push("encryption must be an object.");
    return;
  }

  if (!encryptionModes.includes(value.mode as EncryptionMode)) {
    failures.push(
      `encryption.mode must be one of ${encryptionModes.join(", ")}.`,
    );
    return;
  }

  const audienceType = isRecord(audience) ? audience.type : undefined;
  if (value.mode === "none") {
    if (audienceType !== "public") {
      failures.push(
        "encryption.mode none is allowed only for public audiences.",
      );
    }
    return;
  }

  requireString(value, "keyId", failures, "encryption.keyId");
  requireBase64Url(value, "nonce", failures, "encryption.nonce");
  if (!Array.isArray(value.recipients) || value.recipients.length === 0) {
    failures.push(
      "encryption.recipients must be a non-empty array for encrypted messages.",
    );
  }
}

function validateReceipt(value: unknown, failures: string[]): void {
  if (!isRecord(value)) {
    failures.push("receipt must be an object.");
    return;
  }

  if (!receiptStates.includes(value.state as ReceiptState)) {
    failures.push(`receipt.state must be one of ${receiptStates.join(", ")}.`);
  }
  requireIsoDate(value, "updatedAt", failures, "receipt.updatedAt");
  if ("byNodeId" in value)
    requireString(value, "byNodeId", failures, "receipt.byNodeId");
  if ("evidenceId" in value)
    requireString(value, "evidenceId", failures, "receipt.evidenceId");
}

function requireString(
  record: Record<string, unknown>,
  key: string,
  failures: string[],
  label = key,
): void {
  if (typeof record[key] !== "string" || record[key].length === 0) {
    failures.push(`${label} must be a non-empty string.`);
  }
}

function requireBase64Url(
  record: Record<string, unknown>,
  key: string,
  failures: string[],
  label = key,
): void {
  const value = record[key];
  if (typeof value !== "string" || !/^[A-Za-z0-9_-]+$/.test(value)) {
    failures.push(`${label} must be base64url text.`);
  }
}

function requireIsoDate(
  record: Record<string, unknown>,
  key: string,
  failures: string[],
  label = key,
): void {
  if (!isIsoDate(record[key]))
    failures.push(`${label} must be an ISO-8601 UTC date.`);
}

function requireIntegerRange(
  record: Record<string, unknown>,
  key: string,
  min: number,
  max: number,
  failures: string[],
  label = key,
): void {
  const value = record[key];
  if (
    !Number.isInteger(value) ||
    (value as number) < min ||
    (value as number) > max
  ) {
    failures.push(`${label} must be an integer from ${min} to ${max}.`);
  }
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

function isStringArray(value: unknown): value is string[] {
  return (
    Array.isArray(value) && value.every((item) => typeof item === "string")
  );
}

function isIsoDate(value: unknown): value is string {
  return (
    typeof value === "string" &&
    /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z$/.test(value) &&
    !Number.isNaN(Date.parse(value))
  );
}
