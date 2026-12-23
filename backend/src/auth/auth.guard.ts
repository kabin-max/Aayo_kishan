import {
  type CanActivate,
  createParamDecorator,
  type ExecutionContext,
  Inject,
  Injectable,
  SetMetadata,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { getStorageToken, type ThrottlerStorage } from '@nestjs/throttler';
import type { Request } from 'express';
import { ApiError } from '../common/errors.js';
import { type Limit, OVERALL_LIMIT, SIGN_OUT_LIMIT } from '../common/rate-limits.js';
import { Database } from '../database/database.js';
import { AccessTokens, type SignedIn } from './access-tokens.js';

const PUBLIC = 'kisan:public';
const SIGNS_OUT = 'kisan:signs-out';

/** Opens a route to people who are not signed in. Every other route is closed. */
export const Public = () => SetMetadata(PUBLIC, true);

/** Marks the routes that end sessions, which must work even during a flood. */
export const SignsOut = () => SetMetadata(SIGNS_OUT, true);

type SignedInRequest = Request & { signedIn?: SignedIn };

/** The signed-in user and session. */
export const Me = createParamDecorator((_: unknown, context: ExecutionContext): SignedIn => {
  return signedInOf(context.switchToHttp().getRequest());
});

export function signedInOf(request: SignedInRequest): SignedIn {
  if (!request.signedIn) throw new ApiError('unauthenticated');
  return request.signedIn;
}

@Injectable()
export class AuthGuard implements CanActivate {
  constructor(
    private readonly reflector: Reflector,
    private readonly tokens: AccessTokens,
    private readonly db: Database,
    @Inject(getStorageToken()) private readonly counters: ThrottlerStorage,
  ) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    if (this.reflector.getAllAndOverride<boolean>(PUBLIC, [context.getHandler(), context.getClass()])) {
      return true;
    }
    const request = context.switchToHttp().getRequest<SignedInRequest>();
    const token = /^Bearer ([\w.-]+)$/i.exec(request.headers.authorization ?? '')?.[1];
    const signedIn = token ? await this.tokens.verify(token) : null;
    if (!signedIn) throw new ApiError('unauthenticated');

    // Signing out has its own count. Otherwise someone who stole a session could
    // use up the owner's limit and so stop the owner from ending that session.
    const signsOut = this.reflector.get<boolean>(SIGNS_OUT, context.getHandler()) === true;

    // Counted by session first, so that a flood never reaches the database. By
    // user only afterwards: a stolen, ended session must not use up their limit.
    if (signsOut) await this.count(`sign-out:${signedIn.sessionId}`, SIGN_OUT_LIMIT);
    else await this.count(`session:${signedIn.sessionId}`, OVERALL_LIMIT);
    if (!(await this.isActive(signedIn))) throw new ApiError('unauthenticated');
    if (!signsOut) await this.count(`user:${signedIn.userId}`, OVERALL_LIMIT);

    request.signedIn = signedIn;
    return true;
  }

  private async count(key: string, { limit, ttl }: Limit): Promise<void> {
    const { isBlocked } = await this.counters.increment(key, ttl, limit, ttl, 'overall');
    if (isBlocked) throw new ApiError('rate_limited');
  }

  /** Makes sign-out take effect at once. The database also learns that the newest tokens have arrived. */
  private async isActive({ sessionId, generation }: SignedIn): Promise<boolean> {
    const [row] = await this.db.asNobody((tx) =>
      tx.query<{ active: boolean }>('select app.session_active($1, $2) as active', [
        sessionId,
        generation,
      ]),
    );
    return row?.active === true;
  }
}
