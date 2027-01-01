import {
  Body,
  Controller,
  Get,
  HttpCode,
  Post,
  Query,
  UseFilters,
  UseGuards,
} from "@nestjs/common";

import type { Session } from "../accounts/account-store";
import { RefusalFilter } from "../accounts/refusal";
import { CurrentSession, SessionGuard } from "../accounts/session.guard";
import {
  SignedAnswer,
  SyncPullAnswer,
  SyncPushAnswer,
} from "../protocol/sync-exchange";
import { SyncService } from "./sync.service";

@Controller("api/mobile/sync")
@UseFilters(RefusalFilter)
@UseGuards(SessionGuard)
export class SyncController {
  constructor(private readonly sync: SyncService) {}

  @Post("push")
  @HttpCode(200)
  push(
    @CurrentSession() session: Session,
    @Body() body: unknown,
  ): SignedAnswer<SyncPushAnswer> {
    return this.sync.push(session, body);
  }

  @Get("pull")
  pull(
    @CurrentSession() session: Session,
    @Query() query: unknown,
  ): SignedAnswer<SyncPullAnswer> {
    return this.sync.pull(session, query);
  }
}
