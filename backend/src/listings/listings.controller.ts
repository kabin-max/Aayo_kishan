import { Body, Controller, Get, HttpCode, Post, Query } from '@nestjs/common';
import type { SignedIn } from '../auth/access-tokens.js';
import { Me } from '../auth/auth.guard.js';
import { IdParam } from '../common/id.param.js';
import { PageQuery } from '../common/pagination.js';
import { BrowseQuery, CreateListingBody } from './listings.dto.js';
import { ListingsService } from './listings.service.js';

@Controller('v1/listings')
export class ListingsController {
  constructor(private readonly listings: ListingsService) {}

  @Get()
  browse(@Me() me: SignedIn, @Query() query: BrowseQuery) {
    return this.listings.browse(me.userId, query);
  }

  // Before ":id", which would match "mine" too.
  @Get('mine')
  mine(@Me() me: SignedIn, @Query() query: PageQuery) {
    return this.listings.mine(me.userId, query);
  }

  @Get(':id')
  get(@Me() me: SignedIn, @IdParam() id: string) {
    return this.listings.get(me.userId, id);
  }

  @Post()
  create(@Me() me: SignedIn, @Body() body: CreateListingBody) {
    return this.listings.create(me.userId, body);
  }

  @Post(':id/close')
  @HttpCode(204)
  async close(@Me() me: SignedIn, @IdParam() id: string): Promise<void> {
    await this.listings.close(me.userId, id);
  }
}
