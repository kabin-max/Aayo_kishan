import { Controller, Get, Module } from '@nestjs/common';
import { Public } from '../auth/auth.guard.js';
import { LIMITS, RateLimit } from '../common/rate-limits.js';
import { Database } from '../database/database.js';

@Controller('health')
export class HealthController {
  constructor(private readonly db: Database) {}

  /** Fails with 500 when the database cannot be reached. */
  @Public()
  @RateLimit(LIMITS.health)
  @Get()
  async check() {
    await this.db.asNobody((tx) => tx.query('select 1'));
    return { status: 'ok' };
  }
}

@Module({ controllers: [HealthController] })
export class HealthModule {}
