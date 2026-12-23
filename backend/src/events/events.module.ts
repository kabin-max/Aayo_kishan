import { Body, Controller, HttpCode, Module, Post } from '@nestjs/common';
import { IsIn, IsInt, IsOptional, Max, Min } from 'class-validator';
import type { SignedIn } from '../auth/access-tokens.js';
import { Me } from '../auth/auth.guard.js';
import { LIMITS, RateLimit } from '../common/rate-limits.js';
import { ShortText } from '../common/validation.js';
import { Database } from '../database/database.js';

class LogEventBody {
  @IsIn(['search', 'view'])
  type!: string;

  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(2_147_483_647)
  produceTypeId?: number | null;

  @IsOptional()
  @ShortText(80)
  district?: string | null;
}

@Controller('v1/events')
export class EventsController {
  constructor(private readonly db: Database) {}

  @Post()
  @HttpCode(204)
  @RateLimit(LIMITS.event)
  async log(@Me() me: SignedIn, @Body() body: LogEventBody): Promise<void> {
    await this.db.asUser(me.userId, (tx) =>
      tx.query('select app.log_event($1, $2, $3)', [body.type, body.produceTypeId, body.district]),
    );
  }
}

@Module({ controllers: [EventsController] })
export class EventsModule {}
