import { Inject, Injectable } from '@nestjs/common';
import { ApiError } from '../common/errors.js';
import { Database } from '../database/database.js';
import { type Profile, ProfilesService } from '../profiles/profiles.service.js';
import { ACCESS_TOKEN_SECONDS, AccessTokens, type SignedIn } from './access-tokens.js';
import type { RequestCodeBody, VerifyCodeBody } from './auth.dto.js';
import { Secrets } from './secrets.js';
import { SMS_SENDER, type SmsSender } from './sms.js';

export interface Session {
  accessToken: string;
  refreshToken: string;
  expiresIn: number;
  profile: Profile | null;
}

/** After entering a code. The device token gives this phone its own limit for codes. */
export interface FirstSession extends Session {
  deviceToken: string;
}

@Injectable()
export class AuthService {
  constructor(
    private readonly db: Database,
    private readonly secrets: Secrets,
    private readonly tokens: AccessTokens,
    private readonly profiles: ProfilesService,
    @Inject(SMS_SENDER) private readonly sms: SmsSender,
  ) {}

  /** The answer is the same whether or not the device token was valid. */
  async requestCode({ phone, deviceId, deviceToken }: RequestCodeBody): Promise<{ challengeId: string }> {
    const code = this.secrets.newCode();
    const [row] = await this.db.asNobody((tx) =>
      tx.query<{ id: string }>('select app.otp_create($1, $2, $3, $4) as id', [
        phone,
        this.secrets.hashCode(deviceId, code),
        this.secrets.hashDevice(deviceId),
        deviceToken ? this.secrets.hashDeviceToken(deviceToken) : null,
      ]),
    );
    await this.sms.send(phone, `Kisan: ${code} तपाईंको लगइन कोड हो। Your login code, valid for 5 minutes.`);
    return { challengeId: row!.id };
  }

  async verifyCode({ challengeId, code, deviceId }: VerifyCodeBody): Promise<FirstSession> {
    const refreshToken = this.secrets.newToken();
    const deviceToken = this.secrets.newToken();
    // Nothing may throw inside: a failed try has to be committed to be counted.
    const signedIn = await this.db.asNobody(async (tx): Promise<SignedIn | null> => {
      const [verified] = await tx.query<{ account: string | null }>(
        'select app.otp_verify($1, $2, $3) as account',
        [challengeId, this.secrets.hashCode(deviceId, code), this.secrets.hashDeviceToken(deviceToken)],
      );
      if (!verified?.account) return null;
      const [session] = await tx.query<{ session_id: string; generation: number }>(
        'select session_id, generation from app.session_create($1, $2, $3)',
        [verified.account, this.secrets.hashRefreshToken(refreshToken), this.secrets.hashDevice(deviceId)],
      );
      return { userId: verified.account, sessionId: session!.session_id, generation: session!.generation };
    });
    if (!signedIn) throw new ApiError('invalid_code');
    return { ...(await this.toSession(signedIn, refreshToken)), deviceToken };
  }

  async refresh(oldToken: string): Promise<Session> {
    const refreshToken = this.secrets.newToken();
    // Forbidden reuse of an old token returns no row; the commit keeps the revocation.
    const [row] = await this.db.asNobody((tx) =>
      tx.query<{ session_id: string; account_id: string; generation: number }>(
        'select session_id, account_id, generation from app.session_rotate($1, $2)',
        [this.secrets.hashRefreshToken(oldToken), this.secrets.hashRefreshToken(refreshToken)],
      ),
    );
    if (!row) throw new ApiError('invalid_refresh_token');
    const { account_id: userId, session_id: sessionId, generation } = row;
    return this.toSession({ userId, sessionId, generation }, refreshToken);
  }

  async logout({ userId, sessionId }: SignedIn): Promise<void> {
    await this.db.asUser(userId, (tx) => tx.query('select app.session_revoke($1)', [sessionId]));
  }

  async logoutAll({ userId }: SignedIn): Promise<void> {
    await this.db.asUser(userId, (tx) => tx.query('select app.session_revoke_all($1)', [userId]));
  }

  private async toSession(signedIn: SignedIn, refreshToken: string): Promise<Session> {
    const [accessToken, profile] = await Promise.all([
      this.tokens.sign(signedIn),
      this.profiles.find(signedIn.userId),
    ]);
    return { accessToken, refreshToken, expiresIn: ACCESS_TOKEN_SECONDS, profile };
  }
}
