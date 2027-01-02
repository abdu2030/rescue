import {
  BadRequestException,
  ConflictException,
  HttpException,
  HttpStatus,
  Injectable,
  Logger,
  OnApplicationShutdown,
  UnauthorizedException,
} from "@nestjs/common";
import { createHash } from "node:crypto";

import { CentreEnvironment } from "../config/app-environment";
import {
  answerType,
  GatewayAnswer,
  GatewayRefusal,
  GatewayResult,
  readGatewayBatch,
} from "../protocol/gateway-batch";
import {
  assertPayloadMatchesHash,
  decodeCompact,
  hasValidSignature,
  isUnknownTime,
  MessageEnvelope,
  messageLifetime,
  payloadHashFor,
  sealedMode,
  signerOf,
  validateMessageEnvelope,
} from "../protocol/message-envelope";
import { ServerIdentity } from "../server-identity/server-identity";
import { beginsIncident, MessageStore } from "./message-store";
import { UploadLimits } from "./upload-limits";

/** A phone that must wait before it may come again. */
export class TooManyMessagesException extends HttpException {
  constructor(readonly seconds: number) {
    super("Too many messages.", HttpStatus.TOO_MANY_REQUESTS);
  }
}

export interface GatewayRules {
  centre: CentreEnvironment;

  /** Practice and real use never mix. */
  isExercise: boolean;
}

/**
 * Takes the reports that phones hand over, their own and those of others.
 *
 * The phone that brings a report proves only which device it is. What counts for
 * the report is the signature of its writer. Neither tells who the person is.
 */
@Injectable()
export class GatewayService implements OnApplicationShutdown {
  /**
   * What one writer may send in three days, once for each SOS and once for all
   * the rest. So nobody loses an SOS because of many corrections.
   */
  static readonly mostOfWriter = 100;

  private readonly log = new Logger(GatewayService.name);
  private readonly limits = new UploadLimits();
  private readonly centreKeyId: string;

  constructor(
    private readonly store: MessageStore,
    private readonly identity: ServerIdentity,
    private readonly rules: GatewayRules,
  ) {
    const { organisationId, publicKey } = rules.centre;
    const fingerprint = createHash("sha256")
      .update(Buffer.from(publicKey, "base64url"))
      .digest("hex");
    this.centreKeyId = `key_${organisationId}_x25519_${fingerprint.slice(0, 16)}`;
  }

  onApplicationShutdown(): void {
    this.store.close();
  }

  take(body: unknown, now = new Date()): GatewayAnswer {
    const signed = readGatewayBatch(body);
    if (!signed) throw new BadRequestException();
    const { batch, signature } = signed;
    const { batchId } = batch;
    const deviceId = signerOf(batch, signature);
    if (!deviceId) throw new UnauthorizedException();

    // Without the name of the device, because who brought a report tells who was
    // near whom.
    const batchKey = payloadHashFor([deviceId, batchId]).value;
    const batchHash = payloadHashFor(batch).value;
    const before = this.store.answerTo(batchKey);
    if (before) {
      if (before.batchHash !== batchHash) throw new ConflictException();
      return { type: answerType, batchId, results: before.results };
    }

    const wait = this.limits.take(deviceId, batch.messages.length, now);
    if (wait > 0) throw new TooManyMessagesException(wait);

    const results = this.store.atOnce(() => {
      const results = batch.messages.map((text) => this.takeOne(text, now));
      this.store.keepAnswer(batchKey, batchHash, results, now);
      return results;
    });
    this.note(results);
    return { type: answerType, batchId, results };
  }

  private takeOne(text: string, now: Date): GatewayResult {
    const message = this.read(text);
    if (!message) return { outcome: "refused", reason: "notValid" };
    const { envelope, payload } = message;
    // What is sealed is a text. Everything else could be read by everybody.
    if (typeof payload !== "string") {
      return { outcome: "refused", reason: "notAllowed" };
    }
    const reason = this.refusalOf(envelope, payload, now);
    if (reason) return { outcome: "refused", reason };

    const known = this.store.find(envelope);
    if (known) {
      // Another phone brought it before. All of them get the same receipt.
      return known.signature === envelope.signature.value
        ? { outcome: "received", receipt: known.receipt }
        : { outcome: "refused", reason: "notValid" };
    }
    if (beginsIncident(envelope) && this.store.hasBegun(envelope)) {
      return { outcome: "refused", reason: "notValid" };
    }
    const sent = this.store.countOf(
      envelope.logicalClock.nodeId,
      now.getTime() - messageLifetime,
      envelope.payloadType === "incident.sos.created.v1",
    );
    if (sent >= GatewayService.mostOfWriter) {
      return { outcome: "refused", reason: "full" };
    }
    const receipt = this.identity.receiptFor(
      envelope,
      this.store.nextCounter(),
      now,
    );
    this.store.add(envelope, payload, receipt, now);
    return { outcome: "received", receipt };
  }

  /** Null for everything that is no message. */
  private read(
    text: string,
  ): { envelope: MessageEnvelope; payload: unknown } | null {
    try {
      const { envelope, payload } = decodeCompact(
        Buffer.from(text, "base64url"),
      );
      if (validateMessageEnvelope(envelope).length > 0) return null;
      return { envelope: envelope as MessageEnvelope, payload };
    } catch {
      return null;
    }
  }

  /** The same rules as on a phone that carries it. */
  private refusalOf(
    envelope: MessageEnvelope,
    payload: string,
    now: Date,
  ): GatewayRefusal | null {
    const createdAt = Date.parse(envelope.createdAt);
    const expiresAt = Date.parse(envelope.expiresAt);
    const mayComeHere =
      takenTypes.includes(envelope.payloadType) &&
      envelope.audience.type === "incident" &&
      this.isForThisCentre(envelope) &&
      envelope.exercise === this.rules.isExercise &&
      // Reports are signed as a guest, also by registered phones.
      envelope.trustLevel === 0 &&
      expiresAt - createdAt <= messageLifetime;
    if (!mayComeHere) return "notAllowed";
    // It may be a real SOS from a phone whose clock was wrong by years.
    if (now.getTime() >= expiresAt && !isUnknownTime(createdAt)) {
      return "tooOld";
    }
    try {
      assertPayloadMatchesHash(payload, envelope);
    } catch {
      return "notValid";
    }
    // Whether the phone was blocked does not matter. A guest can always send an
    // SOS, and a blocked key is worth no less than one that somebody just made.
    return hasValidSignature(envelope) ? null : "notValid";
  }

  /** Nobody here could open it otherwise, and a receipt would promise that. */
  private isForThisCentre(envelope: MessageEnvelope): boolean {
    const { mode, keyId } = envelope.encryption;
    return mode === sealedMode && keyId === this.centreKeyId;
  }

  /** Only numbers. A log is read by more people than the reports. */
  private note(results: GatewayResult[]): void {
    const counts: Record<string, number> = {};
    for (const result of results) {
      const name = result.outcome === "refused" ? result.reason : "received";
      counts[name] = (counts[name] ?? 0) + 1;
    }
    this.log.log(`Batch: ${JSON.stringify(counts)}`);
  }
}

/**
 * The description of a photo or recording is missing. A receipt for it would say
 * that the file is here, and phones cannot hand over files yet.
 */
const takenTypes = [
  "incident.sos.created.v1",
  "incident.report.created.v1",
  "incident.corrected.v1",
  "incident.cancelled.v1",
];
