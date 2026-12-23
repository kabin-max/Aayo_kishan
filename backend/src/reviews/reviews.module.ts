import { Body, Controller, Module, Post } from '@nestjs/common';
import { IsInt, IsOptional, Max, Min } from 'class-validator';
import type { SignedIn } from '../auth/access-tokens.js';
import { Me } from '../auth/auth.guard.js';
import { IdParam } from '../common/id.param.js';
import { LongText } from '../common/validation.js';
import { Database } from '../database/database.js';

class CreateReviewBody {
  @IsInt()
  @Min(1)
  @Max(5)
  rating!: number;

  @IsOptional()
  @LongText(0, 1000)
  comment?: string | null;
}

@Controller('v1/orders/:id/review')
export class ReviewsController {
  constructor(private readonly db: Database) {}

  @Post()
  async create(
    @Me() me: SignedIn,
    @IdParam() orderId: string,
    @Body() body: CreateReviewBody,
  ): Promise<{ id: string }> {
    const [row] = await this.db.asUser(me.userId, (tx) =>
      tx.query<{ id: string }>('select app.create_review($1, $2, $3) as id', [
        orderId,
        body.rating,
        body.comment,
      ]),
    );
    return { id: row!.id };
  }
}

@Module({ controllers: [ReviewsController] })
export class ReviewsModule {}
