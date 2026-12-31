import {
  Body,
  Controller,
  Get,
  HttpCode,
  Param,
  Post,
  UseFilters,
  UseGuards,
} from "@nestjs/common";

import { SignedAuthorisationSnapshot } from "../protocol/authorisation-snapshot";
import type { Session } from "./account-store";
import { DevicesService, DeviceView } from "./devices.service";
import { RefusalFilter } from "./refusal";
import { CurrentSession, SessionGuard } from "./session.guard";

@Controller("api/mobile")
@UseFilters(RefusalFilter)
@UseGuards(SessionGuard)
export class DevicesController {
  constructor(private readonly devices: DevicesService) {}

  @Post("devices/challenge")
  @HttpCode(200)
  challenge(@CurrentSession() session: Session): { challenge: string } {
    return this.devices.challenge(session);
  }

  @Post("devices/register")
  @HttpCode(200)
  register(
    @CurrentSession() session: Session,
    @Body() body: unknown,
  ): SignedAuthorisationSnapshot {
    return this.devices.register(session, body);
  }

  @Get("devices")
  list(@CurrentSession() session: Session): { devices: DeviceView[] } {
    return { devices: this.devices.list(session) };
  }

  @Post("devices/:deviceId/revoke")
  @HttpCode(204)
  revoke(
    @CurrentSession() session: Session,
    @Param("deviceId") deviceId: string,
    @Body() body: unknown,
  ): void {
    this.devices.revoke(session, deviceId, body);
  }

  @Get("authorisation")
  authorisation(
    @CurrentSession() session: Session,
  ): SignedAuthorisationSnapshot {
    return this.devices.authorisation(session);
  }
}
