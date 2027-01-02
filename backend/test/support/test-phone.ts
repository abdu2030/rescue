import {
  createHash,
  createPrivateKey,
  createPublicKey,
  KeyObject,
  randomBytes,
  sign,
} from "node:crypto";
import { readFileSync } from "node:fs";
import { join } from "node:path";

import { CentreEnvironment } from "../../src/config/app-environment";
import {
  batchType,
  SignedGatewayBatch,
} from "../../src/protocol/gateway-batch";
import {
  DeviceRegistration,
  registrationType,
  SignedDeviceRegistration,
} from "../../src/protocol/device-registration";
import {
  canonicalizeJson,
  encodeCompact,
  MessageEnvelope,
  messageLifetime,
  namesOfKey,
  payloadHashFor,
  signedContentOf,
} from "../../src/protocol/message-envelope";

/** For a server that runs on the real clock. */
export function today(): Partial<MessageEnvelope> {
  const now = Date.now();
  return {
    createdAt: new Date(now).toISOString(),
    expiresAt: new Date(now + messageLifetime).toISOString(),
  };
}

export interface ProtocolFixture {
  name: string;
  payload: unknown;

  /** What travels instead of the payload. */
  sealed?: unknown;
  envelope: MessageEnvelope;
  compact?: string;
}

export function readFixture<T = ProtocolFixture>(fileName: string): T {
  const fixtures = join(
    __dirname,
    "..",
    "..",
    "..",
    "docs",
    "protocol",
    "fixtures",
  );
  return JSON.parse(readFileSync(join(fixtures, fileName), "utf8")) as T;
}

/** Everybody can calculate these keys, so they are worth nothing outside tests. */
export function testKey(
  label: string,
  kind: "ed25519" | "x25519" = "ed25519",
): KeyObject {
  const seed = createHash("sha256").update(label).digest();
  const number = kind === "ed25519" ? "70" : "6e";
  const start = Buffer.from(`302e020100300506032b65${number}04220420`, "hex");
  return createPrivateKey({
    key: Buffer.concat([start, seed]),
    format: "der",
    type: "pkcs8",
  });
}

export function publicHalf(key: KeyObject): string {
  return createPublicKey(key).export({ format: "jwk" }).x ?? "";
}

/** The centre for which the messages in the fixtures are locked. */
export const testCentre: CentreEnvironment = {
  organisationId: "org_addis_field_exercise",
  publicKey: publicHalf(testKey("rescuemesh test centre", "x25519")),
};

export interface TestMessage {
  envelope: MessageEnvelope;
  payload: unknown;
}

/** Signs like a phone, also what an honest phone would never sign. */
export class TestPhone {
  private readonly key: KeyObject;
  readonly publicKey: string;
  readonly deviceId: string;
  readonly keyId: string;
  private counter = 0;

  constructor(label: string) {
    this.key = testKey(label);
    this.publicKey = publicHalf(this.key);
    ({ deviceId: this.deviceId, keyId: this.keyId } = namesOfKey(
      this.publicKey,
    ));
  }

  /** An SOS that is locked for the centre, unless [changes] say otherwise. */
  message(
    changes: Partial<MessageEnvelope> = {},
    payload: unknown = randomBytes(90).toString("base64url"),
  ): TestMessage {
    const { envelope } = readFixture("sos-envelope.v1.1.json");
    const content = signedContentOf({
      ...envelope,
      envelopeId: `env_${randomBytes(16).toString("hex")}`,
      messageId: `msg_${randomBytes(16).toString("hex")}`,
      logicalClock: { nodeId: this.deviceId, counter: ++this.counter },
      audience: {
        type: "incident",
        incidentId: `inc_${randomBytes(16).toString("hex")}`,
      },
      payloadHash: payloadHashFor(payload),
      ...changes,
    });
    return {
      envelope: {
        ...content,
        signature: this.sign(content),
        hopsMade: 0,
      } as MessageEnvelope,
      payload,
    };
  }

  /** "I can help", as a member writes it, unless [changes] say otherwise. */
  availability(
    organisationId: string,
    accountId: string,
    availableMinutes: unknown,
    changes: Partial<MessageEnvelope> = {},
  ): TestMessage {
    return this.message(
      {
        priority: "normal",
        trustLevel: 2,
        audience: { type: "organisation", organisationId },
        hopLimit: 0,
        payloadType: "member.availability.changed.v1",
        encryption: { mode: "unsealed" },
        ...changes,
      },
      { accountId, availableMinutes },
    );
  }

  /** What a coordinator asks [assigneeId] to do. */
  assignment(
    organisationId: string,
    accountId: string,
    assigneeId: unknown,
    content: Record<string, unknown> = {},
    changes: Partial<MessageEnvelope> = {},
  ): TestMessage {
    return this.message(
      {
        priority: "normal",
        trustLevel: 3,
        audience: { type: "organisation", organisationId },
        hopLimit: 0,
        payloadType: "assignment.changed.v1",
        encryption: { mode: "unsealed" },
        ...changes,
      },
      {
        accountId,
        assignmentId: `task_${"1".repeat(32)}`,
        assigneeId,
        isOpen: true,
        title: "Check the bridge",
        place: "Bole, near the river",
        ...content,
      },
    );
  }

  /** What a member says about an emergency. */
  incidentChange(
    organisationId: string,
    content: Record<string, unknown>,
    changes: Partial<MessageEnvelope> = {},
  ): TestMessage {
    return this.message(
      {
        priority: "normal",
        trustLevel: 2,
        audience: { type: "organisation", organisationId },
        hopLimit: 0,
        payloadType: "incident.changed.v1",
        encryption: { mode: "unsealed" },
        ...changes,
      },
      content,
    );
  }

  batch(
    messages: (TestMessage | string)[],
    batchId = `bat_${randomBytes(16).toString("hex")}`,
  ): SignedGatewayBatch {
    const batch = {
      type: batchType,
      batchId,
      messages: messages.map((message) =>
        typeof message === "string" ? message : compact(message),
      ),
    } as const;
    return { batch, signature: this.sign(batch) };
  }

  registration(
    challenge: string,
    changes: Partial<DeviceRegistration> = {},
  ): SignedDeviceRegistration {
    const registration: DeviceRegistration = {
      type: registrationType,
      challenge,
      label: "My phone",
      platform: "android",
      appVersion: "0.1.0",
      capabilities: {
        type: "session.capabilities.v1",
        messageVersions: ["rescuemesh.message-envelope.v1.1"],
        takes: ["incident.sos.created.v1"],
        maxMessageBytes: 16384,
        maxChunkBytes: 262144,
      },
      ...changes,
    };
    return { registration, signature: this.sign(registration) };
  }

  sign(content: unknown): MessageEnvelope["signature"] {
    return {
      algorithm: "ed25519",
      keyId: this.keyId,
      publicKey: this.publicKey,
      value: sign(
        null,
        Buffer.from(canonicalizeJson(content), "utf8"),
        this.key,
      ).toString("base64url"),
    };
  }
}

export function compact({ envelope, payload }: TestMessage): string {
  return encodeCompact(envelope, payload).toString("base64url");
}

export function fromFixture(fileName: string): TestMessage {
  const { envelope, sealed, payload } = readFixture(fileName);
  return { envelope, payload: sealed ?? payload };
}
