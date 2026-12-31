import { NestFactory } from "@nestjs/core";
import type { NestExpressApplication } from "@nestjs/platform-express";

import { AppModule } from "./app.module";
import { BackendEnvironment } from "./config/app-environment";
import { maxBatchBytes } from "./protocol/gateway-batch";

/** What is needed of the answer of Express. */
interface Response {
  setHeader(name: string, value: string): unknown;
}

export async function createApp(
  environment: BackendEnvironment,
): Promise<NestExpressApplication> {
  const app = await NestFactory.create<NestExpressApplication>(
    AppModule.with(environment),
    { bodyParser: false },
  );

  app.disable("x-powered-by");
  app.useBodyParser("json", { limit: maxBatchBytes });
  // Nothing here may stay in a store on the way or in a browser.
  app.use((_: unknown, response: Response, next: () => void) => {
    response.setHeader("Cache-Control", "no-store");
    next();
  });
  app.enableShutdownHooks();
  app.enableCors({
    origin:
      environment.corsOrigins.length > 0 ? environment.corsOrigins : false,
  });
  return app;
}
