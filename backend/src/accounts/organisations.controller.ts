import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  Param,
  Post,
  Put,
  UseFilters,
  UseGuards,
} from "@nestjs/common";

import type { Session } from "./account-store";
import {
  MemberDeviceView,
  MemberView,
  NewInvitation,
  OrganisationsService,
} from "./organisations.service";
import { RefusalFilter } from "./refusal";
import { CurrentSession, SessionGuard } from "./session.guard";

/** For administrators, and later for the pages of the web platform. */
@Controller("api/organisations/:organisationId")
@UseFilters(RefusalFilter)
@UseGuards(SessionGuard)
export class OrganisationsController {
  constructor(private readonly organisations: OrganisationsService) {}

  @Post("invitations")
  invite(
    @CurrentSession() session: Session,
    @Param("organisationId") organisationId: string,
    @Body() body: unknown,
  ): NewInvitation {
    return this.organisations.invite(session, organisationId, body);
  }

  @Get("members")
  members(
    @CurrentSession() session: Session,
    @Param("organisationId") organisationId: string,
  ): { members: MemberView[] } {
    return { members: this.organisations.members(session, organisationId) };
  }

  @Put("members/:accountId/regions")
  @HttpCode(204)
  setRegions(
    @CurrentSession() session: Session,
    @Param("organisationId") organisationId: string,
    @Param("accountId") accountId: string,
    @Body() body: unknown,
  ): void {
    this.organisations.setRegions(session, organisationId, accountId, body);
  }

  @Delete("members/:accountId")
  @HttpCode(204)
  remove(
    @CurrentSession() session: Session,
    @Param("organisationId") organisationId: string,
    @Param("accountId") accountId: string,
  ): void {
    this.organisations.remove(session, organisationId, accountId);
  }

  @Get("devices")
  devices(
    @CurrentSession() session: Session,
    @Param("organisationId") organisationId: string,
  ): { devices: MemberDeviceView[] } {
    return { devices: this.organisations.devices(session, organisationId) };
  }
}
