import {
  createDecipheriv,
  createHash,
  createHmac,
  createPublicKey,
  diffieHellman,
  KeyObject,
  verify,
} from "node:crypto";
import { deflateSync, inflateSync } from "node:zlib";

export const messageEnvelopeSchemaVersion = "rescuemesh.message-envelope.v1.1";
export const payloadCanonicalization = "json-c14n-v1";
export const maxHopLimit = 32;
export const maxTrustLevel = 4;
export const maxTextEnvelopeBytes = 16 * 1024;

/** Phones check and keep this much of a photo or recording at once. */
export const pieceBytes = 256 * 1024;
export const maxFileBytes = 64 * 1024 * 1024;

/** Phones need a report no longer than this, whatever its writer says. */
export const messageLifetime = 72 * 60 * 60 * 1000;

/** Over how many phones a message of a guest travels. */
export const guestHops = 7;

/** Payload families this version accepts, with the lowest level that may send them. */
export const minimumTrustLevels: Readonly<Record<string, number>> = {
  "incident.sos.created.v1": 0,
  "incident.report.created.v1": 0,
  "incident.corrected.v1": 0,
  "incident.cancelled.v1": 0,
  "incident.attachment.added.v1": 0,
  // Most receipts need more. That depends on what they say.
  "message.receipt.v1": 0,
  "public.alert.issued.v1": 4,
  "device.revoked.v1": 4,
  "emergency.numbers.published.v1": 4,
  "service.settings.published.v1": 4,
  "courier.drop-point.published.v1": 4,
  "place.published.v1": 4,
  "download.published.v1": 4,
  "server.keys.published.v1": 4,
  "member.availability.changed.v1": 2,
  "assignment.changed.v1": 3,
  "incident.changed.v1": 2,
};

/**
 * What may leave a phone readable. Receipts say no more than that a phone or the
 * centre has a message. The others go to this server and nowhere else.
 */
const readableTypes = [
  "message.receipt.v1",
  "member.availability.changed.v1",
  "assignment.changed.v1",
  "incident.changed.v1",
];

/** Shared with the phones. Changing one character needs a new schema version. */
const compactDictionary = [
  '[{"audience":{"incidentId":"inc_","type":"incident"},"createdAt":"2026-01-01T00:00:00.000Z",',
  '"encryption":{"keyId":"key_","mode":"xchacha20-poly1305","nonce":"","recipients":[{"id":"org_","type":"organisation"}]},',
  '"envelopeId":"env_","exercise":false,"expiresAt":"2026-01-01T00:00:00.000Z","hopLimit":7,"hopsMade":0,',
  '"logicalClock":{"counter":1,"nodeId":"dev_"},"messageId":"msg_",',
  '"payloadHash":{"algorithm":"sha-256","canonicalization":"json-c14n-v1","value":""},',
  '"payloadType":"incident.sos.created.v1","priority":"critical","schemaVersion":"rescuemesh.message-envelope.v1.1",',
  '"signature":{"algorithm":"ed25519","keyId":"key_dev__ed25519_","publicKey":"","value":""},"trustLevel":0},',
  '{"batteryPercent":50,"capturedAt":"2026-01-01T00:00:00.000Z","incidentId":"inc_","language":"am",',
  '"location":{"accuracyMeters":10,"capturedAt":"2026-01-01T00:00:00.000Z","latitudeE7":90,"longitudeE7":387,"source":"gps"},',
  '"reporterScope":"guest","revisionId":"rev_","revisionNumber":1}]',
].join("");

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

/** HPKE, RFC 9180. The name says which algorithms are used. */
export const sealedMode = "hpke-x25519-sha256-chacha20-poly1305";

export const encryptionModes = ["none", "unsealed", sealedMode] as const;
export type EncryptionMode = (typeof encryptionModes)[number];

export const receiptStates = [
  "draft",
  "queued",
  "relayed",
  "uploaded",
  "received",
  "acknowledged",
  "verified",
  "expired",
  "cancelled",
  "rejected",
  "failed",
] as const;
export type ReceiptState = (typeof receiptStates)[number];

/** States that need a receipt, with the lowest level that may sign for them. */
export const receiptTrustLevels: Readonly<
  Partial<Record<ReceiptState, number>>
> = {
  relayed: 0,
  uploaded: 0,
  received: 4,
  acknowledged: 3,
  verified: 3,
  rejected: 3,
};

export const refusalReasons = [
  "duplicate",
  "notEnoughInformation",
  "outsideArea",
  "other",
] as const;
export type RefusalReason = (typeof refusalReasons)[number];

export const cancellationReasons = [
  "mistake",
  "noLongerNeeded",
  "duplicate",
] as const;
export type CancellationReason = (typeof cancellationReasons)[number];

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
  publicKey: string;
  value: string;
}

export interface EncryptionRecipient {
  type: "organisation" | "role" | "device" | "guest";
  id: string;
}

export interface EncryptionMetadata {
  mode: EncryptionMode;
  keyId?: string;
  recipients?: EncryptionRecipient[];
}

export interface MessageEnvelope {
  schemaVersion: typeof messageEnvelopeSchemaVersion;
  envelopeId: string;
  messageId: string;
  createdAt: string;
  expiresAt: string;
  logicalClock: LogicalClock;
  priority: MessagePriority;
  trustLevel: number;
  exercise: boolean;
  audience: MessageAudience;
  hopLimit: number;
  payloadType: string;
  payloadHash: PayloadHash;
  encryption: EncryptionMetadata;
  signature: SignatureMetadata;
  hopsMade: number;
}

const envelopeFields = new Set<string>([
  "schemaVersion",
  "envelopeId",
  "messageId",
  "createdAt",
  "expiresAt",
  "logicalClock",
  "priority",
  "trustLevel",
  "exercise",
  "audience",
  "hopLimit",
  "payloadType",
  "payloadHash",
  "encryption",
  "signature",
  "hopsMade",
]);

const allowedReceiptTransitions: Readonly<
  Record<ReceiptState, readonly ReceiptState[]>
> = {
  draft: ["queued"],
  // Receipts can be lost on the way. Each one proves its own state, so a later
  // one may skip states.
  queued: [
    "relayed",
    "uploaded",
    "received",
    "acknowledged",
    "verified",
    "expired",
    "cancelled",
    "rejected",
    "failed",
  ],
  relayed: [
    "uploaded",
    "received",
    "acknowledged",
    "verified",
    "expired",
    "cancelled",
    "rejected",
    "failed",
  ],
  uploaded: [
    "received",
    "acknowledged",
    "verified",
    "expired",
    "cancelled",
    "rejected",
  ],
  received: ["acknowledged", "verified", "expired", "cancelled", "rejected"],
  acknowledged: ["verified", "expired", "cancelled", "rejected"],
  verified: ["expired", "cancelled"],
  expired: [],
  cancelled: [],
  rejected: [],
  // The attempt may have worked although the phone did not notice it.
  failed: [
    "queued",
    "relayed",
    "uploaded",
    "received",
    "acknowledged",
    "verified",
    "expired",
    "cancelled",
    "rejected",
  ],
};

export function canonicalizeJson(value: unknown): string {
  if (value === null) return "null";

  if (typeof value === "string") return JSON.stringify(value);

  if (typeof value === "number") {
    // Languages write fractions differently, which would change the hash.
    if (!Number.isSafeInteger(value)) {
      throw new Error("Only whole numbers can be canonicalized.");
    }

    return String(value === 0 ? 0 : value);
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

/**
 * No message is older than the app. An earlier date says only that the clock of
 * the phone was wrong, for example because its battery was empty. Nobody knows
 * then when the message was written. The app has the same date.
 */
const earliestTime = Date.UTC(2026, 0);

export function isUnknownTime(time: number): boolean {
  return time < earliestTime;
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
  requireIntegerRange(envelope, "trustLevel", 0, maxTrustLevel, failures);
  if (typeof envelope.exercise !== "boolean") {
    failures.push("exercise must be true or false.");
  }
  requireIntegerRange(envelope, "hopLimit", 0, maxHopLimit, failures);
  requireIntegerRange(envelope, "hopsMade", 0, maxHopLimit, failures);
  if (Number(envelope.hopsMade) > Number(envelope.hopLimit)) {
    failures.push("hopsMade must not be above hopLimit.");
  }
  for (const field of Object.keys(envelope)) {
    if (!envelopeFields.has(field)) failures.push(`${field} is not allowed.`);
  }

  const payloadType = String(envelope.payloadType);
  const minimumTrustLevel = Object.hasOwn(minimumTrustLevels, payloadType)
    ? minimumTrustLevels[payloadType]
    : undefined;
  if (minimumTrustLevel === undefined) {
    failures.push("payloadType is not supported.");
  } else if (Number(envelope.trustLevel) < minimumTrustLevel) {
    failures.push(`${payloadType} needs a higher trustLevel.`);
  }

  validateLogicalClock(envelope.logicalClock, failures);
  validatePriority(envelope.priority, failures);
  validateAudience(envelope.audience, failures);
  validatePayloadHash(envelope.payloadHash, failures);
  failures.push(...signatureFailures(envelope.signature));
  validateEncryption(envelope, failures);

  if (isIsoDate(envelope.createdAt) && isIsoDate(envelope.expiresAt)) {
    if (Date.parse(envelope.expiresAt) <= Date.parse(envelope.createdAt)) {
      failures.push("expiresAt must be after createdAt.");
    }
  }

  return failures;
}

/**
 * Checks what a receipt says. `trustLevel` must be proven by the caller and not
 * be taken from the envelope, where it is only a claim.
 */
export function validateDeliveryReceipt(
  payload: unknown,
  trustLevel: number,
): string[] {
  if (!isRecord(payload)) return ["receipt must be an object."];
  const failures: string[] = [];

  requireString(payload, "messageId", failures);
  const minimum = Object.hasOwn(receiptTrustLevels, String(payload.state))
    ? receiptTrustLevels[payload.state as ReceiptState]
    : undefined;
  if (minimum === undefined) {
    failures.push("state must be one that needs a receipt.");
  } else if (trustLevel < minimum) {
    failures.push(`${String(payload.state)} needs a higher trust level.`);
  }

  const hasReason = refusalReasons.includes(payload.reason as RefusalReason);
  if (payload.state === "rejected" ? !hasReason : "reason" in payload) {
    failures.push("reason must be given for a refusal, and only then.");
  }
  for (const field of Object.keys(payload)) {
    if (!["messageId", "state", "reason"].includes(field)) {
      failures.push(`${field} is not allowed.`);
    }
  }
  return failures;
}

/**
 * What everybody can read about a locked photo or recording. The key is in the
 * sealed half of the message, for {@link openSealed}.
 */
export interface AttachedFile {
  bytes: number;
  hash: string;
  pieceBytes: number;

  /** The SHA-256 hashes of all pieces, one after the other. */
  pieces: string;
}

/** Checks the payload of an `incident.attachment.added.v1` message. */
export function validateAttachedFile(payload: unknown): string[] {
  if (!isRecord(payload) || !isRecord(payload.file)) {
    return ["file must be an object."];
  }
  const failures: string[] = [];
  const { file } = payload;

  requireBase64Url(payload, "sealed", failures);
  requireIntegerRange(file, "bytes", 1, maxFileBytes, failures);
  if (file.pieceBytes !== pieceBytes) {
    failures.push(`pieceBytes must be ${pieceBytes}.`);
  }
  requireBase64Url(file, "hash", failures);
  requireBase64Url(file, "pieces", failures);
  if (failures.length > 0) return failures;

  if (hashCount(file.hash) !== 1) failures.push("hash must be one hash.");
  if (hashCount(file.pieces) !== Math.ceil(Number(file.bytes) / pieceBytes)) {
    failures.push("pieces must have one hash for each piece.");
  }
  const fields = [...Object.keys(payload), ...Object.keys(file)];
  for (const field of fields) {
    if (!attachedFileFields.has(field))
      failures.push(`${field} is not allowed.`);
  }
  return failures;
}

const attachedFileFields = new Set<string>([
  "file",
  "sealed",
  "bytes",
  "hash",
  "pieceBytes",
  "pieces",
]);

function hashCount(text: unknown): number {
  return Buffer.from(String(text), "base64url").length / 32;
}

export function isTerminalReceiptState(state: ReceiptState): boolean {
  return allowedReceiptTransitions[state].length === 0;
}

export function canTransitionReceiptState(
  from: ReceiptState,
  to: ReceiptState,
): boolean {
  return allowedReceiptTransitions[from].includes(to);
}

/**
 * Whether the message is unchanged and comes from the device it names. This
 * does not say who the person is or that the content is true.
 */
export function hasValidSignature(envelope: MessageEnvelope): boolean {
  const signer = signerOf(signedContentOf(envelope), envelope.signature);
  return signer !== null && signer === envelope.logicalClock.nodeId;
}

/** Everything except these two is signed, so an added field is noticed too. */
export function signedContentOf(
  envelope: MessageEnvelope,
): Partial<MessageEnvelope> {
  const content: Partial<MessageEnvelope> = { ...envelope };
  delete content.signature;
  delete content.hopsMade;
  return content;
}

/** The device that signed exactly this, or null when the signature is wrong. */
export function signerOf(
  content: unknown,
  signature: SignatureMetadata,
): string | null {
  try {
    if (isWeakPublicKey(Buffer.from(signature.publicKey, "base64url"))) {
      return null;
    }
    const { deviceId, keyId } = namesOfKey(signature.publicKey);
    if (signature.keyId !== keyId) return null;
    const isValid = verify(
      null,
      Buffer.from(canonicalizeJson(content), "utf8"),
      createPublicKey({
        key: { kty: "OKP", crv: "Ed25519", x: signature.publicKey },
        format: "jwk",
      }),
      Buffer.from(signature.value, "base64url"),
    );
    return isValid ? deviceId : null;
  } catch {
    // Malformed input is an invalid signature, not a server error.
    return null;
  }
}

/**
 * Whether it is one of the few Ed25519 keys that nobody has a secret for,
 * although a signature that anybody can write fits them. The phones refuse the
 * same list, see `weak_keys.dart`.
 */
function isWeakPublicKey(publicKey: Buffer): boolean {
  if (publicKey.length !== 32) return true;
  const bytes = Buffer.from(publicKey);
  // The highest bit is only a sign, and every sign is weak.
  bytes.writeUInt8(bytes.readUInt8(31) & 0x7f, 31);
  return weakPublicKeys.has(bytes.toString("hex"));
}

const weakPublicKeys = new Set([
  "0000000000000000000000000000000000000000000000000000000000000000",
  "0100000000000000000000000000000000000000000000000000000000000000",
  "26e8958fc2b227b045c3f489f2ef98f0d5dfac05d3c63339b13802886d53fc05",
  "c7176a703d4dd84fba3c0b760d10670f2a2053fa2c39ccc64ec7fd7792ac037a",
  "ecffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f",
  "edffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f",
  "eeffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f",
]);

/** The names of a device and of its key follow from the public half of the key. */
export function namesOfKey(publicKey: string): {
  deviceId: string;
  keyId: string;
} {
  const fingerprint = createHash("sha256")
    .update(Buffer.from(publicKey, "base64url"))
    .digest("hex");
  const deviceId = `dev_${fingerprint.slice(0, 24)}`;
  const keyId = `key_${deviceId}_ed25519_${fingerprint.slice(24, 40)}`;
  return { deviceId, keyId };
}

/**
 * Opens what a phone locked for the coordination centre, with HPKE (RFC 9180)
 * in base mode. Throws when the text was changed or belongs to another envelope.
 */
export function openSealed(
  envelope: MessageEnvelope,
  sealed: string,
  centreKey: KeyObject,
): unknown {
  const bytes = Buffer.from(sealed, "base64url");
  const phoneKey = bytes.subarray(0, 32);
  const ownKey = Buffer.from(
    createPublicKey(centreKey).export({ format: "jwk" }).x ?? "",
    "base64url",
  );
  const agreed = diffieHellman({
    privateKey: centreKey,
    publicKey: createPublicKey({
      key: { kty: "OKP", crv: "X25519", x: phoneKey.toString("base64url") },
      format: "jwk",
    }),
  });

  const none = Buffer.alloc(0);
  const kem = new LabelledHkdf(Buffer.from("KEM\0\x20", "latin1"));
  const secret = kem.expand(
    kem.extract(none, "eae_prk", agreed),
    "shared_secret",
    Buffer.concat([phoneKey, ownKey]),
    32,
  );
  const suite = new LabelledHkdf(
    Buffer.from("HPKE\0\x20\0\x01\0\x03", "latin1"),
  );
  const context = Buffer.concat([
    Buffer.from([0]),
    suite.extract(none, "psk_id_hash", none),
    suite.extract(none, "info_hash", Buffer.from("rescuemesh-seal-v1")),
  ]);
  const schedule = suite.extract(secret, "secret", none);

  // Everything that the phone signed, except the hash of this text.
  const bound = Object.fromEntries(
    Object.entries(envelope).filter(
      ([field]) => !["signature", "hopsMade", "payloadHash"].includes(field),
    ),
  );
  const cipher = createDecipheriv(
    "chacha20-poly1305",
    suite.expand(schedule, "key", context, 32),
    suite.expand(schedule, "base_nonce", context, 12),
    { authTagLength: 16 },
  );
  const text = bytes.subarray(32, -16);
  cipher.setAuthTag(bytes.subarray(-16));
  cipher.setAAD(Buffer.from(canonicalizeJson(bound)), {
    plaintextLength: text.length,
  });
  const opened = Buffer.concat([cipher.update(text), cipher.final()]);
  return JSON.parse(opened.toString("utf8")) as unknown;
}

/** HKDF-SHA256 with the labels of HPKE. One round gives up to 32 bytes. */
class LabelledHkdf {
  private readonly suite: Buffer;

  constructor(suite: Buffer) {
    this.suite = suite;
  }

  extract(salt: Buffer, label: string, input: Buffer): Buffer {
    return this.hmac(salt, [this.labelled(label), input]);
  }

  expand(key: Buffer, label: string, info: Buffer, length: number): Buffer {
    const parts = [this.labelled(label), info, Buffer.from([1])];
    return this.hmac(key, [Buffer.from([0, length]), ...parts]).subarray(
      0,
      length,
    );
  }

  private labelled(label: string): Buffer {
    return Buffer.concat([
      Buffer.from("HPKE-v1"),
      this.suite,
      Buffer.from(label),
    ]);
  }

  private hmac(key: Buffer, parts: Buffer[]): Buffer {
    return createHmac("sha256", key).update(Buffer.concat(parts)).digest();
  }
}

/** The copy handed to the next phone. The signature stays valid. */
export function passedOn(envelope: MessageEnvelope): MessageEnvelope {
  if (envelope.hopsMade >= envelope.hopLimit) {
    throw new Error("This message has reached its hop limit.");
  }
  return { ...envelope, hopsMade: envelope.hopsMade + 1 };
}

/** Opens the compact form used for radio and QR. Throws when it is not valid. */
export function decodeCompact(bytes: Uint8Array): {
  envelope: unknown;
  payload: unknown;
} {
  const text = inflateSync(bytes, {
    dictionary: Buffer.from(compactDictionary, "utf8"),
    maxOutputLength: maxTextEnvelopeBytes,
  }).toString("utf8");
  const [envelope, payload] = JSON.parse(text) as [unknown, unknown];
  return { envelope, payload };
}

/** The same form, for an answer. */
export function encodeCompact(
  envelope: MessageEnvelope,
  payload: unknown,
): Buffer {
  return deflateSync(canonicalizeJson([envelope, payload]), {
    dictionary: Buffer.from(compactDictionary, "utf8"),
    level: 9,
  });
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

/** What is missing. Whether the signature is right, only {@link signerOf} says. */
export function signatureFailures(value: unknown): string[] {
  if (!isRecord(value)) return ["signature must be an object."];
  const failures: string[] = [];

  if (value.algorithm !== "ed25519")
    failures.push("signature.algorithm must be ed25519.");
  requireString(value, "keyId", failures, "signature.keyId");
  requireBase64Url(value, "publicKey", failures, "signature.publicKey");
  requireBase64Url(value, "value", failures, "signature.value");
  return failures;
}

function validateEncryption(
  envelope: Record<string, unknown>,
  failures: string[],
): void {
  const { encryption: value, audience } = envelope;
  if (!isRecord(value)) {
    failures.push("encryption must be an object.");
    return;
  }

  if (value.mode === "unsealed") {
    if (!readableTypes.includes(String(envelope.payloadType))) {
      failures.push(
        "unsealed messages must not leave the phone that wrote them.",
      );
    }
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
  if (!Array.isArray(value.recipients) || value.recipients.length === 0) {
    failures.push(
      "encryption.recipients must be a non-empty array for encrypted messages.",
    );
  }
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

export function isRecord(value: unknown): value is Record<string, unknown> {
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

/** Whether it has these fields and no other ones. */
export function hasOnly(
  value: unknown,
  fields: string[],
): value is Record<string, unknown> {
  return (
    isRecord(value) &&
    Object.keys(value).length === fields.length &&
    fields.every((field) => field in value)
  );
}
