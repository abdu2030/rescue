import {
  Body,
  Controller,
  HttpCode,
  Post,
  UseFilters,
  UseGuards,
} from "@nestjs/common";

import type { Session } from "./account-store";
import { AccountsService, NewSession } from "./accounts.service";
import { RefusalFilter } from "./refusal";
import { CurrentSession, SessionGuard } from "./session.guard";

@Controller("api/mobile/account")
@UseFilters(RefusalFilter)
export class AccountController {
  constructor(private readonly accounts: AccountsService) {}

  @Post("join")
  @HttpCode(200)
  join(@Body() body: unknown): Promise<NewSession> {
    return this.accounts.join(body);
  }

  @Post("sign-in")
  @HttpCode(200)
  signIn(@Body() body: unknown): Promise<NewSession> {
    return this.accounts.signIn(body);
  }

  @Post("confirm")
  @HttpCode(204)
  @UseGuards(SessionGuard)
  confirm(
    @CurrentSession() session: Session,
    @Body() body: unknown,
  ): Promise<void> {
    return this.accounts.confirm(session, body);
  }

  @Post("sign-out")
  @HttpCode(204)
  @UseGuards(SessionGuard)
  signOut(@CurrentSession() session: Session): void {
    this.accounts.signOut(session);
  }
}
