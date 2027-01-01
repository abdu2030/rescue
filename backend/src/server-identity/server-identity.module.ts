import { DynamicModule, Logger, Module } from "@nestjs/common";
import { createPrivateKey } from "node:crypto";
import { readFileSync } from "node:fs";

import { BackendEnvironment } from "../config/app-environment";
import { ServerIdentity } from "./server-identity";

@Module({})
export class ServerIdentityModule {
  static with(environment: BackendEnvironment): DynamicModule {
    return {
      module: ServerIdentityModule,
      providers: [
        {
          provide: ServerIdentity,
          useFactory: (): ServerIdentity => identityOf(environment),
        },
      ],
      exports: [ServerIdentity],
    };
  }
}

export function identityOf({
  serverKeyFile,
}: BackendEnvironment): ServerIdentity {
  if (serverKeyFile) {
    return new ServerIdentity(createPrivateKey(readFileSync(serverKeyFile)));
  }
  new Logger(ServerIdentityModule.name).warn(
    "No RESCUEMESH_SERVER_KEY_FILE. Phones will not believe the answers.",
  );
  return ServerIdentity.forOneRun();
}
