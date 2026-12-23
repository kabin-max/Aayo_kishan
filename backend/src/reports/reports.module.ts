import { Body, Controller, Module, Post } from '@nestjs/common';
import { IsIn, IsUUID } from 'class-validator';
import type { SignedIn } from '../auth/access-tokens.js';
import { Me } from '../auth/auth.guard.js';
import { LIMITS, RateLimit } from '../common/rate-limits.js';
import { LongText } from '../common/validation.js';
import { Database } from '../database/database.js';

class CreateReportBody {
  @IsIn(['listing', 'user'])
  targetType!: string;

  @IsUUID()
  targetId!: string;

  @LongText(1, 1000)
  reason!: string;
}

@Controller('v1/reports')
export class ReportsController {
  constructor(private readonly db: Database) {}

  @Post()
  @RateLimit(LIMITS.report)
  async create(@Me() me: SignedIn, @Body() body: CreateReportBody): Promise<{ id: string }> {
    const [row] = await this.db.asUser(me.userId, (tx) =>
      tx.query<{ id: string }>('select app.create_report($1, $2, $3) as id', [
        body.targetType,
        body.targetId,
        body.reason,
      ]),
    );
    return { id: row!.id };
  }
}

@Module({ controllers: [ReportsController] })
export class ReportsModule {}
