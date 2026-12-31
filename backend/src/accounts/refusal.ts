import {
  ArgumentsHost,
  Catch,
  ExceptionFilter,
  HttpException,
  HttpStatus,
} from "@nestjs/common";

/** Why the server did not do it. A phone shows a text for each of them. */
export type RefusalReason = keyof typeof statusOf;

const statusOf = {
  notValid: HttpStatus.BAD_REQUEST,
  /** There is no session, or it ended. */
  signInNeeded: HttpStatus.UNAUTHORIZED,
  /** Says nothing about which of the two is wrong. */
  wrongCredentials: HttpStatus.UNAUTHORIZED,
  /** The password was typed too long ago for something this important. */
  passwordNeeded: HttpStatus.FORBIDDEN,
  /** The code is wrong, used, too old, or meant for another address. */
  wrongInvitation: HttpStatus.FORBIDDEN,
  notAllowed: HttpStatus.FORBIDDEN,
  deviceRevoked: HttpStatus.FORBIDDEN,
  /** The session belongs to no phone. */
  notRegistered: HttpStatus.FORBIDDEN,
  /** The signature does not fit, or the challenge was not the last one. */
  notProven: HttpStatus.FORBIDDEN,
  notFound: HttpStatus.NOT_FOUND,
  /** Somebody else is signed in on this phone. */
  otherAccount: HttpStatus.CONFLICT,
  tooManyDevices: HttpStatus.CONFLICT,
  lastAdministrator: HttpStatus.CONFLICT,
  weakPassword: HttpStatus.UNPROCESSABLE_ENTITY,
  busy: HttpStatus.TOO_MANY_REQUESTS,
} as const;

export class Refusal extends HttpException {
  constructor(
    readonly reason: RefusalReason,

    /** After how many seconds it is worth trying again. */
    readonly seconds?: number,
  ) {
    super({ type: "refusal.v1", reason }, statusOf[reason]);
  }
}

/** What is needed of the answer of Express. */
interface Response {
  status(code: number): Response;
  setHeader(name: string, value: string): unknown;
  json(body: unknown): unknown;
}

@Catch(Refusal)
export class RefusalFilter implements ExceptionFilter<Refusal> {
  catch(refusal: Refusal, host: ArgumentsHost): void {
    const response = host.switchToHttp().getResponse<Response>();
    if (refusal.seconds !== undefined) {
      response.setHeader("Retry-After", String(refusal.seconds));
    }
    response.status(refusal.getStatus()).json(refusal.getResponse());
  }
}
