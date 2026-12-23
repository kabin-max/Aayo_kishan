import { Body, Controller, Get, HttpCode, Post, Query } from '@nestjs/common';
import { IsUUID } from 'class-validator';
import type { SignedIn } from '../auth/access-tokens.js';
import { Me } from '../auth/auth.guard.js';
import { IdParam } from '../common/id.param.js';
import { Amount } from '../common/numbers.js';
import { PageQuery } from '../common/pagination.js';
import { OrdersService } from './orders.service.js';

class RequestOrderBody {
  /** Made by the app, so that sending it again cannot order twice. */
  @IsUUID()
  id!: string;

  @IsUUID()
  listingId!: string;

  @Amount()
  quantityKg!: number;
}

@Controller('v1/orders')
export class OrdersController {
  constructor(private readonly orders: OrdersService) {}

  @Post()
  request(@Me() me: SignedIn, @Body() body: RequestOrderBody) {
    return this.orders.request(me.userId, body.id, body.listingId, body.quantityKg);
  }

  @Get()
  list(@Me() me: SignedIn, @Query() query: PageQuery) {
    return this.orders.list(me.userId, query);
  }

  @Get(':id')
  get(@Me() me: SignedIn, @IdParam() id: string) {
    return this.orders.get(me.userId, id);
  }

  @Post(':id/accept')
  @HttpCode(200)
  accept(@Me() me: SignedIn, @IdParam() id: string) {
    return this.orders.act(me.userId, id, 'accept');
  }

  @Post(':id/decline')
  @HttpCode(200)
  decline(@Me() me: SignedIn, @IdParam() id: string) {
    return this.orders.act(me.userId, id, 'decline');
  }

  @Post(':id/cancel')
  @HttpCode(200)
  cancel(@Me() me: SignedIn, @IdParam() id: string) {
    return this.orders.act(me.userId, id, 'cancel');
  }

  @Post(':id/complete')
  @HttpCode(200)
  complete(@Me() me: SignedIn, @IdParam() id: string) {
    return this.orders.act(me.userId, id, 'complete');
  }
}
