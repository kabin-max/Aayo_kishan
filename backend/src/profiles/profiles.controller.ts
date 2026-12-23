import { Body, Controller, Get, Patch, Post } from '@nestjs/common';
import type { SignedIn } from '../auth/access-tokens.js';
import { Me } from '../auth/auth.guard.js';
import { CreateProfileBody, UpdateProfileBody } from './profiles.dto.js';
import { type Profile, ProfilesService } from './profiles.service.js';

@Controller('v1/profile')
export class ProfilesController {
  constructor(private readonly profiles: ProfilesService) {}

  @Get()
  get(@Me() me: SignedIn): Promise<Profile> {
    return this.profiles.get(me.userId);
  }

  @Post()
  create(@Me() me: SignedIn, @Body() body: CreateProfileBody): Promise<Profile> {
    return this.profiles.create(me.userId, body);
  }

  @Patch()
  update(@Me() me: SignedIn, @Body() body: UpdateProfileBody): Promise<Profile> {
    return this.profiles.update(me.userId, body);
  }
}
