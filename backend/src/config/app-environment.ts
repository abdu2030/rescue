import { join } from "node:path";

export type RescueEnvironment =
  "development" | "staging" | "exercise" | "production";

export interface BackendEnvironment {
  name: RescueEnvironment;
  port: number;
  corsOrigins: string[];

  /** Where the reports are stored. */
  dataDirectory: string;

  /** The maps and languages that phones can load. */
  downloadsDirectory: string;

  /** Holds the secret key that signs the answers. */
  serverKeyFile?: string;

  /** For whom the phones lock their reports. */
  centre: CentreEnvironment;

  /**
   * How long, in milliseconds, a phone without internet may go on after its
   * authorisation ended.
   */
  offlineGrace: number;
}

export interface CentreEnvironment {
  organisationId: string;

  /** The public half. This server never needs the other one. */
  publicKey: string;
}

/** Only for tests, and the same as in the app. */
const testCentre: CentreEnvironment = {
  organisationId: "org_rescuemesh_test_centre",
  publicKey: "ZZ0dupR4RZZBj4hiEBFL583CHuxLqWTmA7c2WiEhHjU",
};

const supportedEnvironments: readonly RescueEnvironment[] = [
  "development",
  "staging",
  "exercise",
  "production",
];

export function loadEnvironment(
  source: NodeJS.ProcessEnv = process.env,
): BackendEnvironment {
  const name = parseEnvironment(source.RESCUEMESH_ENV ?? "development");
  const port = parsePort(source.PORT ?? "3000");
  const corsOrigins = parseCsv(source.CORS_ORIGINS);
  // Only a developer may lose reports, or answer with a key for one day.
  const dataDirectory = read(source, "RESCUEMESH_DATA_DIR", name, "data");

  return {
    name,
    port,
    corsOrigins,
    dataDirectory,
    downloadsDirectory:
      source.RESCUEMESH_DOWNLOADS_DIR || join(dataDirectory, "downloads"),
    serverKeyFile:
      name === "development"
        ? source.RESCUEMESH_SERVER_KEY_FILE
        : read(source, "RESCUEMESH_SERVER_KEY_FILE", name),
    centre: parseCentre(source, name),
    offlineGrace: parseHours(source.RESCUEMESH_OFFLINE_GRACE_HOURS ?? "72"),
  };
}

function read(
  source: NodeJS.ProcessEnv,
  variable: string,
  environment: RescueEnvironment,
  forDevelopers?: string,
): string {
  const value = source[variable];
  if (value) return value;
  if (environment === "development" && forDevelopers) return forDevelopers;

  throw new Error(`${variable} is required in ${environment}.`);
}

function parseCentre(
  source: NodeJS.ProcessEnv,
  environment: RescueEnvironment,
): CentreEnvironment {
  const organisationId = source.RESCUEMESH_CENTRE_ID;
  const publicKey = source.RESCUEMESH_CENTRE_KEY;
  if (organisationId && publicKey) return { organisationId, publicKey };
  if (organisationId || publicKey || environment === "production") {
    throw new Error(
      "RESCUEMESH_CENTRE_ID and RESCUEMESH_CENTRE_KEY are required together.",
    );
  }
  return testCentre;
}

function parseEnvironment(value: string): RescueEnvironment {
  if (supportedEnvironments.includes(value as RescueEnvironment)) {
    return value as RescueEnvironment;
  }

  throw new Error(
    `Unsupported RESCUEMESH_ENV "${value}". Supported values: ${supportedEnvironments.join(", ")}.`,
  );
}

function parsePort(value: string): number {
  const port = Number(value);
  if (!Number.isInteger(port) || port < 1 || port > 65535) {
    throw new Error("PORT must be an integer between 1 and 65535.");
  }

  return port;
}

/** At most a month, because a role that was taken away counts so long. */
function parseHours(value: string): number {
  const hours = Number(value);
  if (!value || !Number.isInteger(hours) || hours < 0 || hours > 720) {
    throw new Error(
      "RESCUEMESH_OFFLINE_GRACE_HOURS must be an integer between 0 and 720.",
    );
  }

  return hours * 60 * 60 * 1000;
}

function parseCsv(value?: string): string[] {
  if (!value) return [];

  return value
    .split(",")
    .map((item) => item.trim())
    .filter(Boolean);
}
