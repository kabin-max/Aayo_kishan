import { type CanActivate, type ExecutionContext, Injectable } from '@nestjs/common';
import { signedInOf } from '../auth/auth.guard.js';
import { ApiError } from '../common/errors.js';
import { Database } from '../database/database.js';

/**
 * Only farmers add photos. Checked here because no database function is
 * involved. As a guard it runs before the upload is read.
 */
@Injectable()
export class FarmerGuard implements CanActivate {
  constructor(private readonly db: Database) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    await this.check(signedInOf(context.switchToHttp().getRequest()).userId);
    return true;
  }

  async check(userId: string): Promise<void> {
    const [profile] = await this.db.asUser(userId, (tx) =>
      tx.query<{ role: string; is_suspended: boolean }>(
        'select role, is_suspended from public.profiles where id = $1',
        [userId],
      ),
    );
    if (!profile) throw new ApiError('profile_required');
    if (profile.is_suspended) throw new ApiError('suspended');
    if (profile.role !== 'farmer') throw new ApiError('wrong_role');
  }
}
