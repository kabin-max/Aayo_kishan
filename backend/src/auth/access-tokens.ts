import { Injectable } from '@nestjs/common';
import { jwtVerify, SignJWT } from 'jose';
import { AppConfig } from '../config/config.js';

export const ACCESS_TOKEN_SECONDS = 15 * 60;
const ISSUER = 'kisan-api';
const AUDIENCE = 'kisan-app';

export interface SignedIn {
  userId: string;
  sessionId: string;
  /** Rises with each refresh. Tells the database which refresh token has arrived. */
  generation: number;
}

@Injectable()
export class AccessTokens {
  private readonly key: Uint8Array;

  constructor(config: AppConfig) {
    this.key = new TextEncoder().encode(config.accessTokenSecret);
  }

  sign({ userId, sessionId, generation }: SignedIn): Promise<string> {
    return new SignJWT({ sid: sessionId, gen: generation })
      .setProtectedHeader({ alg: 'HS256' })
      .setSubject(userId)
      .setIssuer(ISSUER)
      .setAudience(AUDIENCE)
      .setIssuedAt()
      .setExpirationTime(`${ACCESS_TOKEN_SECONDS}s`)
      .sign(this.key);
  }

  /** Null for anything but a valid, current token of this API. */
  async verify(token: string): Promise<SignedIn | null> {
    try {
      const { payload } = await jwtVerify(token, this.key, {
        algorithms: ['HS256'],
        issuer: ISSUER,
        audience: AUDIENCE,
        requiredClaims: ['sub', 'sid', 'gen', 'exp'],
      });
      return { userId: String(payload.sub), sessionId: String(payload.sid), generation: Number(payload.gen) };
    } catch {
      return null;
    }
  }
}
