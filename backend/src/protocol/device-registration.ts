import {
  hasOnly,
  SignatureMetadata,
  signatureFailures,
} from "./message-envelope";

/** What a phone says about itself, and signs with its device key. */
export interface DeviceRegistration {
  type: typeof registrationType;

  /** The secret that the server gave to this session a moment ago. */
  challenge: string;

  /** The person chose it, to recognise the phone in the list. */
  label: string;
  platform: (typeof platforms)[number];
  appVersion: string;
  capabilities: DeviceCapabilities;
}

/** The same as between two phones, without how full or empty this one is. */
export interface DeviceCapabilities {
  type: "session.capabilities.v1";
  messageVersions: string[];
  takes: string[];
  maxMessageBytes: number;
  maxChunkBytes: number;
}

export interface SignedDeviceRegistration {
  registration: DeviceRegistration;
  signature: SignatureMetadata;
}

export const registrationType = "device.registration.v1";
export const longestLabel = 40;
const platforms = ["android", "ios"] as const;
const mostNames = 32;

/** Null for everything that is not exactly a signed registration. */
export function readDeviceRegistration(
  body: unknown,
): SignedDeviceRegistration | null {
  if (!hasOnly(body, ["registration", "signature"])) return null;
  const { registration, signature } = body;
  const isRegistration =
    hasOnly(registration, [
      "type",
      "challenge",
      "label",
      "platform",
      "appVersion",
      "capabilities",
    ]) &&
    registration.type === registrationType &&
    fits(registration.challenge, /^[A-Za-z0-9_-]{43}$/) &&
    isLabel(registration.label) &&
    platforms.some((platform) => platform === registration.platform) &&
    fits(registration.appVersion, /^[0-9A-Za-z.+-]{1,32}$/) &&
    areCapabilities(registration.capabilities) &&
    signatureFailures(signature).length === 0;
  return isRegistration ? (body as unknown as SignedDeviceRegistration) : null;
}

/** Signs that nobody sees could make a name look like another one. */
function isLabel(value: unknown): boolean {
  return (
    typeof value === "string" &&
    value.trim() === value &&
    value.length > 0 &&
    [...value].length <= longestLabel &&
    !/[\p{Cc}\p{Cf}\p{Zl}\p{Zp}\p{Cs}\p{Co}]/u.test(value)
  );
}

function areCapabilities(value: unknown): boolean {
  return (
    hasOnly(value, [
      "type",
      "messageVersions",
      "takes",
      "maxMessageBytes",
      "maxChunkBytes",
    ]) &&
    value.type === "session.capabilities.v1" &&
    areNames(value.messageVersions) &&
    areNames(value.takes) &&
    isSize(value.maxMessageBytes) &&
    isSize(value.maxChunkBytes)
  );
}

function areNames(value: unknown): boolean {
  return (
    Array.isArray(value) &&
    value.length <= mostNames &&
    value.every((name) =>
      fits(name, /^[a-z][A-Za-z0-9.-]{0,55}\.v\d{1,4}(\.\d{1,4})?$/),
    )
  );
}

function isSize(value: unknown): boolean {
  return Number.isSafeInteger(value) && (value as number) >= 0;
}

function fits(value: unknown, form: RegExp): boolean {
  return typeof value === "string" && form.test(value);
}
