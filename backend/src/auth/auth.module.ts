import { Module } from '@nestjs/common';
import { APP_GUARD } from '@nestjs/core';
import { ProfilesModule } from '../profiles/profiles.module.js';
import { AccessTokens } from './access-tokens.js';
import { AuthController } from './auth.controller.js';
import { AuthGuard } from './auth.guard.js';
import { AuthService } from './auth.service.js';
import { Secrets } from './secrets.js';

@Module({
  imports: [ProfilesModule],
  controllers: [AuthController],
  providers: [AuthService, AccessTokens, Secrets, { provide: APP_GUARD, useClass: AuthGuard }],
})
export class AuthModule {}
