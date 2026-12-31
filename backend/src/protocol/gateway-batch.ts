import {
  isRecord,
  SignatureMetadata,
  signatureFailures,
} from "./message-envelope";

/** What a phone with internet hands over at once. */
export interface GatewayBatch {
  type: typeof batchType;

  /** A repeated request with the same id gets the same answer. */
  batchId: string;

  /** In the compact form, as base64url. */
  messages: string[];
}

export interface SignedGatewayBatch {
  batch: GatewayBatch;
  signature: SignatureMetadata;
}

/** Why the server did not store a message. The names are those of the phones. */
export type GatewayRefusal =
  "notValid" | "notAllowed" | "tooOld" | "revoked" | "full";

export type GatewayResult =
  /** It is stored. The signed receipt is in the compact form, as base64url. */
  | { outcome: "received"; receipt: string }
  | { outcome: "refused"; reason: GatewayRefusal };

export interface GatewayAnswer {
  type: typeof answerType;
  batchId: string;

  /** One for each message, in the same order. */
  results: GatewayResult[];
}

export const batchType = "gateway.batch.v1";
export const answerType = "gateway.answer.v1";
export const maxBatchMessages = 20;

/** 20 of the largest messages as base64url, with their frame. */
export const maxBatchBytes = 512 * 1024;

/** Null for everything that is not exactly a signed batch. */
export function readGatewayBatch(body: unknown): SignedGatewayBatch | null {
  if (!hasOnly(body, ["batch", "signature"])) return null;
  const { batch, signature } = body;
  if (!hasOnly(batch, ["type", "batchId", "messages"])) return null;
  const { type, batchId, messages } = batch;
  const isBatch =
    type === batchType &&
    typeof batchId === "string" &&
    /^bat_[0-9a-f]{32}$/.test(batchId) &&
    Array.isArray(messages) &&
    messages.length > 0 &&
    messages.length <= maxBatchMessages &&
    messages.every((message) => typeof message === "string") &&
    signatureFailures(signature).length === 0;
  return isBatch ? (body as unknown as SignedGatewayBatch) : null;
}

function hasOnly(
  value: unknown,
  fields: string[],
): value is Record<string, unknown> {
  return (
    isRecord(value) &&
    Object.keys(value).length === fields.length &&
    fields.every((field) => field in value)
  );
}
