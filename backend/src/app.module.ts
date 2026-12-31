import { DynamicModule, Module } from "@nestjs/common";

import { AccountsModule } from "./accounts/accounts.module";
import { AppController } from "./app.controller";
import { AppService } from "./app.service";
import { BackendEnvironment } from "./config/app-environment";
import { GatewayModule } from "./gateway/gateway.module";
import { ServerIdentityModule } from "./server-identity/server-identity.module";

@Module({
  controllers: [AppController],
  providers: [AppService],
})
export class AppModule {
  static with(environment: BackendEnvironment): DynamicModule {
    const identity = ServerIdentityModule.with(environment);
    return {
      module: AppModule,
      imports: [
        AccountsModule.with(environment, identity),
        GatewayModule.with(environment, identity),
      ],
    };
  }
}
