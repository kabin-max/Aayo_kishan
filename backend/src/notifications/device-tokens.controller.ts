import { Body, Controller, Delete, HttpCode, Put } from '@nestjs/common';
import { IsIn, IsString, Length } from 'class-validator';
import type { SignedIn } from '../auth/access-tokens.js';
import { Me } from '../auth/auth.guard.js';
import { LIMITS, RateLimit } from '../common/rate-limits.js';
import { Database } from '../database/database.js';

class DeleteDeviceTokenBody {
  @IsString()
  @Length(1, 1000)
  token!: string;
}

class DeviceTokenBody extends DeleteDeviceTokenBody {
  @IsIn(['android', 'ios'])
  platform!: string;
}

@Controller('v1/device-tokens')
export class DeviceTokensController {
  constructor(private readonly db: Database) {}

  @Put()
  @HttpCode(204)
  @RateLimit(LIMITS.deviceToken)
  async save(@Me() me: SignedIn, @Body() body: DeviceTokenBody): Promise<void> {
    await this.db.asUser(me.userId, (tx) =>
      tx.query('select app.register_device_token($1, $2, $3)', [me.sessionId, body.token, body.platform]),
    );
  }

  @Delete()
  @HttpCode(204)
  @RateLimit(LIMITS.deviceToken)
  async remove(@Me() me: SignedIn, @Body() body: DeleteDeviceTokenBody): Promise<void> {
    await this.db.asUser(me.userId, (tx) =>
      tx.query('delete from public.device_tokens where token = $1 and user_id = $2', [body.token, me.userId]),
    );
  }
}
