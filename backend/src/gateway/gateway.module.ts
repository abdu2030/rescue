import { DynamicModule, Module } from "@nestjs/common";
import { mkdirSync } from "node:fs";
import { join } from "node:path";

import { BackendEnvironment } from "../config/app-environment";
import { ServerIdentity } from "../server-identity/server-identity";
import { SqliteFile } from "../storage/sqlite-file";
import { GatewayController } from "./gateway.controller";
import { GatewayService } from "./gateway.service";
import { MessageStore } from "./message-store";

@Module({})
export class GatewayModule {
  static with(
    environment: BackendEnvironment,
    identity: DynamicModule,
  ): DynamicModule {
    return {
      module: GatewayModule,
      imports: [identity],
      controllers: [GatewayController],
      providers: [
        {
          provide: GatewayService,
          inject: [ServerIdentity],
          useFactory: (identity: ServerIdentity): GatewayService =>
            new GatewayService(openStore(environment), identity, {
              centre: environment.centre,
              isExercise: environment.name !== "production",
            }),
        },
      ],
    };
  }
}

function openStore({ dataDirectory }: BackendEnvironment): MessageStore {
  mkdirSync(dataDirectory, { recursive: true });
  return new MessageStore(
    new SqliteFile(join(dataDirectory, "gateway.sqlite")),
  );
}
