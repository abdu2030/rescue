import { DynamicModule, Module } from "@nestjs/common";

import { AccountStore } from "../accounts/account-store";
import { BackendEnvironment } from "../config/app-environment";
import { ServerIdentity } from "../server-identity/server-identity";
import { ChangeStore } from "./change-store";
import { SyncController } from "./sync.controller";
import { SyncService } from "./sync.service";

@Module({})
export class SyncModule {
  static with(
    environment: BackendEnvironment,
    identity: DynamicModule,
    accounts: DynamicModule,
  ): DynamicModule {
    return {
      module: SyncModule,
      imports: [identity, accounts],
      controllers: [SyncController],
      providers: [
        {
          provide: SyncService,
          inject: [AccountStore, ChangeStore, ServerIdentity],
          useFactory: (
            accounts: AccountStore,
            changes: ChangeStore,
            identity: ServerIdentity,
          ): SyncService =>
            new SyncService(accounts, changes, identity, {
              isExercise: environment.name !== "production",
            }),
        },
      ],
    };
  }
}
