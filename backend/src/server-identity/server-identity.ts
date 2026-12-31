import {
  createPublicKey,
  generateKeyPairSync,
  KeyObject,
  randomBytes,
  sign,
} from "node:crypto";

import {
  canonicalizeJson,
  encodeCompact,
  guestHops,
  maxTrustLevel,
  MessageEnvelope,
  messageEnvelopeSchemaVersion,
  messageLifetime,
  namesOfKey,
  payloadHashFor,
  SignatureMetadata,
} from "../protocol/message-envelope";

/** The key with which this server speaks for the coordination centre. */
export class ServerIdentity {
  readonly deviceId: string;
  private readonly keyId: string;
  private readonly publicKey: string;

  constructor(private readonly key: KeyObject) {
    if (key.asymmetricKeyType !== "ed25519") {
      throw new Error("The server key must be an Ed25519 key.");
    }
    this.publicKey = createPublicKey(key).export({ format: "jwk" }).x ?? "";
    ({ deviceId: this.deviceId, keyId: this.keyId } = namesOfKey(
      this.publicKey,
    ));
  }

  /** For developers. No phone knows this key, so none believes its answers. */
  static forOneRun(): ServerIdentity {
    return new ServerIdentity(generateKeyPairSync("ed25519").privateKey);
  }

  /**
   * Says to the writer of the message that it is stored here, in the compact
   * form as base64url. Every phone on the way back can check it.
   */
  receiptFor(about: MessageEnvelope, counter: number, now: Date): string {
    const payload = { messageId: about.messageId, state: "received" };
    const content = {
      schemaVersion: messageEnvelopeSchemaVersion,
      envelopeId: newId("env"),
      messageId: newId("msg"),
      createdAt: now.toISOString(),
      expiresAt: new Date(now.getTime() + messageLifetime).toISOString(),
      logicalClock: { nodeId: this.deviceId, counter },
      priority: about.priority,
      trustLevel: maxTrustLevel,
      exercise: about.exercise,
      audience: { type: "device", deviceId: about.logicalClock.nodeId },
      hopLimit: guestHops,
      payloadType: "message.receipt.v1",
      payloadHash: payloadHashFor(payload),
      encryption: { mode: "unsealed" },
    } satisfies Omit<MessageEnvelope, "signature" | "hopsMade">;
    const envelope: MessageEnvelope = {
      ...content,
      signature: this.signatureOf(content),
      hopsMade: 0,
    };
    return encodeCompact(envelope, payload).toString("base64url");
  }

  /** The content has to say what it is, so that it never fits something else. */
  signatureOf(content: object): SignatureMetadata {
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

/** The name says nothing about when, where, or for whom it was made. */
function newId(prefix: string): string {
  return `${prefix}_${randomBytes(16).toString("hex")}`;
}
