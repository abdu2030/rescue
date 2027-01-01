import { DynamicModule, Module } from "@nestjs/common";

import { AccountsModule } from "./accounts/accounts.module";
import { AppController } from "./app.controller";
import { AppService } from "./app.service";
import { BackendEnvironment } from "./config/app-environment";
import { GatewayModule } from "./gateway/gateway.module";
import { ServerIdentityModule } from "./server-identity/server-identity.module";
import { SyncModule } from "./sync/sync.module";

@Module({
  controllers: [AppController],
  providers: [AppService],
})
export class AppModule {
  static with(environment: BackendEnvironment): DynamicModule {
    const identity = ServerIdentityModule.with(environment);
    const accounts = AccountsModule.with(environment, identity);
    return {
      module: AppModule,
      imports: [
        accounts,
        GatewayModule.with(environment, identity),
        SyncModule.with(environment, identity, accounts),
      ],
    };
  }
}
