import { Body, Controller, HttpCode, Post } from '@nestjs/common';
import { LIMITS, RateLimit } from '../common/rate-limits.js';
import type { SignedIn } from './access-tokens.js';
import { RefreshBody, RequestCodeBody, VerifyCodeBody } from './auth.dto.js';
import { Me, Public, SignsOut } from './auth.guard.js';
import { AuthService, type FirstSession, type Session } from './auth.service.js';

@Controller('v1/auth')
export class AuthController {
  constructor(private readonly auth: AuthService) {}

  @Public()
  @RateLimit(LIMITS.requestCode)
  @Post('otp')
  @HttpCode(200)
  requestCode(@Body() body: RequestCodeBody): Promise<{ challengeId: string }> {
    return this.auth.requestCode(body);
  }

  @Public()
  @RateLimit(LIMITS.verify)
  @Post('verify')
  @HttpCode(200)
  verify(@Body() body: VerifyCodeBody): Promise<FirstSession> {
    return this.auth.verifyCode(body);
  }

  @Public()
  @RateLimit(LIMITS.refresh)
  @Post('refresh')
  @HttpCode(200)
  refresh(@Body() body: RefreshBody): Promise<Session> {
    return this.auth.refresh(body.refreshToken);
  }

  @SignsOut()
  @Post('logout')
  @HttpCode(204)
  async logout(@Me() me: SignedIn): Promise<void> {
    await this.auth.logout(me);
  }

  @SignsOut()
  @Post('logout-all')
  @HttpCode(204)
  async logoutAll(@Me() me: SignedIn): Promise<void> {
    await this.auth.logoutAll(me);
  }
}
