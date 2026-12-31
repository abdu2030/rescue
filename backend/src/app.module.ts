import { DynamicModule, Module } from "@nestjs/common";

import { AppController } from "./app.controller";
import { AppService } from "./app.service";
import { BackendEnvironment } from "./config/app-environment";
import { GatewayModule } from "./gateway/gateway.module";

@Module({
  controllers: [AppController],
  providers: [AppService],
})
export class AppModule {
  static with(environment: BackendEnvironment): DynamicModule {
    return {
      module: AppModule,
      imports: [GatewayModule.with(environment)],
    };
  }
}
