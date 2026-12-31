import { randomBytes, scrypt, timingSafeEqual } from "node:crypto";

import { Refusal } from "./refusal";

/** 32 MB and about 0.1 seconds for each try, as OWASP recommends it. */
const cost = { N: 2 ** 15, r: 8, p: 3 };
const keyLength = 32;
export const shortestPassword = 12;
export const longestPassword = 128;

/**
 * How many tries may wait at once. More would only keep everybody waiting,
 * because Node calculates four at a time.
 */
const mostWaiting = 40;
let waiting = 0;

export async function hashPassword(password: string): Promise<string> {
  const salt = randomBytes(16);
  const { N, r, p } = cost;
  const key = await derive(password, salt, cost);
  return [
    "scrypt",
    N,
    r,
    p,
    salt.toString("base64url"),
    key.toString("base64url"),
  ].join("$");
}

/**
 * Takes the same time when there is no account, so that nobody learns from it
 * who has one.
 */
export async function isPassword(
  password: string,
  stored: string | undefined,
): Promise<boolean> {
  const [, N, r, p, salt, key] = (stored ?? nobody).split("$");
  const expected = Buffer.from(key ?? "", "base64url");
  const actual = await derive(password, Buffer.from(salt ?? "", "base64url"), {
    N: Number(N),
    r: Number(r),
    p: Number(p),
  });
  return timingSafeEqual(actual, expected) && stored !== undefined;
}

/** Only what is easy to guess is refused. Rules about signs help nobody. */
export function isStrongEnough(password: string, email: string): boolean {
  const letters = [...password];
  const text = password.toLowerCase();
  const name = email.split("@")[0] ?? "";
  return (
    letters.length >= shortestPassword &&
    letters.length <= longestPassword &&
    new Set(letters).size >= 5 &&
    !(name.length >= 4 && text.includes(name)) &&
    !text.includes("rescuemesh")
  );
}

async function derive(
  password: string,
  salt: Buffer,
  cost: { N: number; r: number; p: number },
): Promise<Buffer> {
  if (waiting >= mostWaiting) throw new Refusal("busy", 5);
  waiting++;
  try {
    return await new Promise<Buffer>((resolve, reject) => {
      scrypt(
        // The same password can be typed in different ways.
        password.normalize("NFKC"),
        salt,
        keyLength,
        { ...cost, maxmem: 256 * cost.N * cost.r },
        (error, key) => (error ? reject(error) : resolve(key)),
      );
    });
  } finally {
    waiting--;
  }
}

const nobody = [
  "scrypt",
  cost.N,
  cost.r,
  cost.p,
  Buffer.alloc(16).toString("base64url"),
  Buffer.alloc(keyLength).toString("base64url"),
].join("$");
