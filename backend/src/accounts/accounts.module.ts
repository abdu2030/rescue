import { DynamicModule, Module } from "@nestjs/common";
import { mkdirSync } from "node:fs";
import { join } from "node:path";

import { BackendEnvironment } from "../config/app-environment";
import { ServerIdentity } from "../server-identity/server-identity";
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
          provide: AccountStore,
          useFactory: (): AccountStore => openAccounts(environment),
        },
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
    };
  }
}

export function openAccounts({
  dataDirectory,
}: BackendEnvironment): AccountStore {
  mkdirSync(dataDirectory, { recursive: true });
  return new AccountStore(join(dataDirectory, "accounts.sqlite"));
}
