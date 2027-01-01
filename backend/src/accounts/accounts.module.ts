import { DynamicModule, Module } from "@nestjs/common";
import { mkdirSync } from "node:fs";
import { join } from "node:path";

import { BackendEnvironment } from "../config/app-environment";
import { ServerIdentity } from "../server-identity/server-identity";
import { SqliteFile } from "../storage/sqlite-file";
import { ChangeStore } from "../sync/change-store";
import { AccountController } from "./account.controller";
import { AccountStore } from "./account-store";
import { AccountsService } from "./accounts.service";
import { DevicesController } from "./devices.controller";
import { DevicesService } from "./devices.service";
import { OrganisationsController } from "./organisations.controller";
import { OrganisationsService } from "./organisations.service";

@Module({})
export class AccountsModule {
  static with(
    environment: BackendEnvironment,
    identity: DynamicModule,
  ): DynamicModule {
    return {
      module: AccountsModule,
      imports: [identity],
      controllers: [
        AccountController,
        DevicesController,
        OrganisationsController,
      ],
      providers: [
        {
          provide: SqliteFile,
          useFactory: (): SqliteFile => openAccounts(environment),
        },
        AccountStore,
        ChangeStore,
        AccountsService,
        OrganisationsService,
        {
          provide: DevicesService,
          inject: [AccountStore, ServerIdentity],
          useFactory: (
            store: AccountStore,
            identity: ServerIdentity,
          ): DevicesService =>
            new DevicesService(store, identity, {
              isExercise: environment.name !== "production",
              offlineGrace: environment.offlineGrace,
            }),
        },
      ],
      exports: [AccountStore, AccountsService, ChangeStore],
    };
  }
}

/** The members of all organisations, and what they tell each other. */
export function openAccounts({
  dataDirectory,
}: BackendEnvironment): SqliteFile {
  mkdirSync(dataDirectory, { recursive: true });
  return new SqliteFile(join(dataDirectory, "accounts.sqlite"));
}
