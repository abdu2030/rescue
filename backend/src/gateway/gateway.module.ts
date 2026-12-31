import { DynamicModule, Logger, Module } from "@nestjs/common";
import { createPrivateKey } from "node:crypto";
import { mkdirSync, readFileSync } from "node:fs";
import { join } from "node:path";

import { BackendEnvironment } from "../config/app-environment";
import { GatewayController } from "./gateway.controller";
import { GatewayService } from "./gateway.service";
import { MessageStore } from "./message-store";
import { ServerIdentity } from "./server-identity";

@Module({})
export class GatewayModule {
  static with(environment: BackendEnvironment): DynamicModule {
    return {
      module: GatewayModule,
      controllers: [GatewayController],
      providers: [
        {
          provide: GatewayService,
          useFactory: (): GatewayService =>
            new GatewayService(
              openStore(environment),
              identityOf(environment),
              {
                centre: environment.centre,
                isExercise: environment.name !== "production",
              },
            ),
        },
      ],
    };
  }
}

function openStore({ dataDirectory }: BackendEnvironment): MessageStore {
  mkdirSync(dataDirectory, { recursive: true });
  return new MessageStore(join(dataDirectory, "gateway.sqlite"));
}

function identityOf({ serverKeyFile }: BackendEnvironment): ServerIdentity {
  if (serverKeyFile) {
    return new ServerIdentity(createPrivateKey(readFileSync(serverKeyFile)));
  }
  new Logger(GatewayModule.name).warn(
    "No RESCUEMESH_SERVER_KEY_FILE. Phones will not believe the answers.",
  );
  return ServerIdentity.forOneRun();
}
