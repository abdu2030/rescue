import {
  CanActivate,
  createParamDecorator,
  ExecutionContext,
  Injectable,
} from "@nestjs/common";

import { Session } from "./account-store";
import { AccountsService } from "./accounts.service";

/** What is needed of the request of Express. */
interface Request {
  headers: { authorization?: string };
  session?: Session;
}

/** Lets only people through who are signed in, and never a withdrawn phone. */
@Injectable()
export class SessionGuard implements CanActivate {
  constructor(private readonly accounts: AccountsService) {}

  canActivate(context: ExecutionContext): boolean {
    const request = context.switchToHttp().getRequest<Request>();
    const [, token] =
      /^Bearer ([A-Za-z0-9_-]{43})$/.exec(
        request.headers.authorization ?? "",
      ) ?? [];
    request.session = this.accounts.sessionOf(token);
    return true;
  }
}

export const CurrentSession = createParamDecorator(
  (_: unknown, context: ExecutionContext): Session => {
    const { session } = context.switchToHttp().getRequest<Request>();
    if (!session) throw new Error("The SessionGuard is missing.");
    return session;
  },
);
