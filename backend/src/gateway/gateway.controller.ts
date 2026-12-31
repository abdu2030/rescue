import { Body, Controller, HttpCode, Post, Res } from "@nestjs/common";

import { GatewayAnswer } from "../protocol/gateway-batch";
import { GatewayService, TooManyMessagesException } from "./gateway.service";

/** What is needed of the answer of Express. */
interface Response {
  setHeader(name: string, value: string): unknown;
}

@Controller("api/mobile/gateway")
export class GatewayController {
  constructor(private readonly gateway: GatewayService) {}

  @Post("batch")
  @HttpCode(200)
  take(
    @Body() body: unknown,
    @Res({ passthrough: true }) response: Response,
  ): GatewayAnswer {
    try {
      return this.gateway.take(body);
    } catch (error) {
      if (error instanceof TooManyMessagesException) {
        response.setHeader("Retry-After", String(error.seconds));
      }
      throw error;
    }
  }
}
