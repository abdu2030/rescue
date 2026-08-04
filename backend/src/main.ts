import "reflect-metadata";
import { NestFactory } from "@nestjs/core";

import { AppModule } from "./app.module";
import { loadEnvironment } from "./config/app-environment";

async function bootstrap(): Promise<void> {
  const environment = loadEnvironment();
  const app = await NestFactory.create(AppModule);

  app.enableShutdownHooks();
  app.enableCors({
    origin:
      environment.corsOrigins.length > 0 ? environment.corsOrigins : false,
  });

  await app.listen(environment.port);
}

void bootstrap();
