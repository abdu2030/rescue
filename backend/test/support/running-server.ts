import type { NestExpressApplication } from "@nestjs/platform-express";
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { AddressInfo } from "node:net";
import { tmpdir } from "node:os";
import { join } from "node:path";

import { createApp } from "../../src/create-app";
import { testCentre, testKey } from "./test-phone";

/** The whole server with a folder and a port of its own. */
export interface RunningServer {
  app: NestExpressApplication;
  address: string;

  /** For the files that phones can load. */
  downloads: string;
  stop(): Promise<void>;
}

export async function startServer(): Promise<RunningServer> {
  const folder = mkdtempSync(join(tmpdir(), "rescuemesh-"));
  const serverKeyFile = join(folder, "server.pem");
  writeFileSync(
    serverKeyFile,
    testKey("rescuemesh test organisation").export({
      type: "pkcs8",
      format: "pem",
    }),
  );
  const downloads = join(folder, "downloads");
  mkdirSync(downloads);
  const app = await createApp({
    name: "exercise",
    port: 0,
    corsOrigins: [],
    dataDirectory: join(folder, "data"),
    downloadsDirectory: downloads,
    serverKeyFile,
    centre: testCentre,
    offlineGrace: 72 * 60 * 60 * 1000,
  });
  await app.listen(0, "127.0.0.1");
  const { port } = app.getHttpServer().address() as AddressInfo;
  return {
    app,
    address: `http://127.0.0.1:${port}`,
    downloads,
    stop: async (): Promise<void> => {
      await app.close();
      rmSync(folder, { recursive: true });
    },
  };
}
