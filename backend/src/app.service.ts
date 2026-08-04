import { Injectable } from "@nestjs/common";

import { loadEnvironment } from "./config/app-environment";

export interface HealthResponse {
  status: "ok";
  service: "rescuemesh-backend";
  environment: string;
}

@Injectable()
export class AppService {
  health(): HealthResponse {
    const environment = loadEnvironment();

    return {
      status: "ok",
      service: "rescuemesh-backend",
      environment: environment.name,
    };
  }
}
