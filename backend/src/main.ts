import "reflect-metadata";

import { loadEnvironment } from "./config/app-environment";
import { createApp } from "./create-app";

async function bootstrap(): Promise<void> {
  const environment = loadEnvironment();
  const app = await createApp(environment);

  await app.listen(environment.port);
}

void bootstrap();
