import { createHash, randomBytes, randomInt } from "node:crypto";

/** Without letters and digits that look or sound like others. */
const codeLetters = "23456789ABCDEFGHJKMNPQRSTVWXYZ";
const codeLength = 12;

export function newId(prefix: string): string {
  return `${prefix}_${randomBytes(16).toString("hex")}`;
}

/** 256 bits, for sessions and challenges. */
export function newSecret(): string {
  return randomBytes(32).toString("base64url");
}

/** 58 bits, for people who read it aloud or copy it from paper. */
export function newInvitationCode(): string {
  const letters = Array.from(
    { length: codeLength },
    () => codeLetters[randomInt(codeLetters.length)],
  ).join("");
  return letters.replace(/(.{4})(?=.)/g, "$1-");
}

/** People write it in small letters, with spaces, or without the lines. */
export function readInvitationCode(text: string): string | null {
  const letters = text.replace(/[\s-]/g, "").toUpperCase();
  const isCode =
    letters.length === codeLength &&
    [...letters].every((letter) => codeLetters.includes(letter));
  return isCode ? letters.replace(/(.{4})(?=.)/g, "$1-") : null;
}

/**
 * What is stored instead of the secret, so that a stolen database opens nothing.
 * Enough for random secrets, and never for passwords.
 */
export function hashOf(secret: string): string {
  return createHash("sha256").update(secret).digest("base64url");
}
