export type RescueEnvironment =
  "development" | "staging" | "exercise" | "production";

export interface BackendEnvironment {
  name: RescueEnvironment;
  port: number;
  corsOrigins: string[];
  jwtSecret?: string;
}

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
  const jwtSecret = source.RESCUEMESH_JWT_SECRET;

  if (name === "production" && !jwtSecret) {
    throw new Error("RESCUEMESH_JWT_SECRET is required in production.");
  }

  return {
    name,
    port,
    corsOrigins,
    jwtSecret,
  };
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

function parseCsv(value?: string): string[] {
  if (!value) return [];

  return value
    .split(",")
    .map((item) => item.trim())
    .filter(Boolean);
}
