import { DynamicModule, Module } from "@nestjs/common";
import { mkdirSync } from "node:fs";
import { join } from "node:path";

import { BackendEnvironment } from "../config/app-environment";
import { DownloadFolder } from "../downloads/download-folder";
import { DownloadsController } from "../downloads/downloads.controller";
import { PublicRecordStore } from "../public-records/public-record-store";
import { PublicRecordsController } from "../public-records/public-records.controller";
import { PublicRecords } from "../public-records/public-records.service";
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
        PublicRecordsController,
        DownloadsController,
      ],
      providers: [
        {
          provide: SqliteFile,
          useFactory: (): SqliteFile => openAccounts(environment),
        },
        AccountStore,
        ChangeStore,
        PublicRecordStore,
        {
          provide: DownloadFolder,
          useFactory: (): DownloadFolder =>
            new DownloadFolder(environment.downloadsDirectory),
        },
        AccountsService,
        OrganisationsService,
        {
          provide: PublicRecords,
          inject: [
            PublicRecordStore,
            AccountStore,
            ChangeStore,
            ServerIdentity,
          ],
          useFactory: (
            records: PublicRecordStore,
            accounts: AccountStore,
            changes: ChangeStore,
            identity: ServerIdentity,
          ): PublicRecords =>
            new PublicRecords(records, accounts, changes, identity, {
              isExercise: environment.name !== "production",
            }),
        },
        {
          provide: DevicesService,
          inject: [AccountStore, ServerIdentity, PublicRecords],
          useFactory: (
            store: AccountStore,
            identity: ServerIdentity,
            records: PublicRecords,
          ): DevicesService =>
            new DevicesService(store, identity, records, {
              isExercise: environment.name !== "production",
              offlineGrace: environment.offlineGrace,
            }),
        },
      ],
      exports: [AccountStore, AccountsService, ChangeStore],
    };
  }
}

/**
 * The members of all organisations, what they tell each other, and what everybody
 * may know.
 */
export function openAccounts({
  dataDirectory,
}: BackendEnvironment): SqliteFile {
  mkdirSync(dataDirectory, { recursive: true });
  return new SqliteFile(join(dataDirectory, "accounts.sqlite"));
}
