import { importPKCS8, SignJWT } from 'jose';
import type { FirebaseAccount } from '../config/config.js';
import type { PushMessage, PushSender } from './push.js';

const TOKEN_URL = 'https://oauth2.googleapis.com/token';
const SCOPE = 'https://www.googleapis.com/auth/firebase.messaging';

/**
 * Firebase Cloud Messaging over its HTTP v1 interface. Two plain requests, so
 * the large firebase-admin package is not needed.
 */
export class FirebasePushSender implements PushSender {
  readonly enabled = true;
  private access?: { token: Promise<string>; validUntil: number };

  constructor(
    private readonly account: FirebaseAccount,
    private readonly request: typeof fetch = fetch,
  ) {}

  async send({ token, title, body, data }: PushMessage): Promise<void> {
    const response = await this.request(
      `https://fcm.googleapis.com/v1/projects/${encodeURIComponent(this.account.projectId)}/messages:send`,
      {
        method: 'POST',
        headers: {
          authorization: `Bearer ${await this.accessToken()}`,
          'content-type': 'application/json',
        },
        body: JSON.stringify({
          message: { token, notification: { title, body }, data, android: { priority: 'high' } },
        }),
        signal: AbortSignal.timeout(10_000),
      },
    );
    await response.body?.cancel();
    if (response.status === 401) this.access = undefined;
    if (!response.ok) throw new PushError(response.status);
  }

  /** Google's token lasts an hour. Parallel sends share one request for it. */
  private accessToken(): Promise<string> {
    if (!this.access || this.access.validUntil < Date.now()) {
      const access = { token: this.fetchAccessToken(), validUntil: Date.now() + 50 * 60_000 };
      this.access = access;
      access.token.catch(() => {
        if (this.access === access) this.access = undefined;
      });
    }
    return this.access.token;
  }

  private async fetchAccessToken(): Promise<string> {
    const assertion = await new SignJWT({ scope: SCOPE })
      .setProtectedHeader({ alg: 'RS256' })
      .setIssuer(this.account.clientEmail)
      .setAudience(TOKEN_URL)
      .setIssuedAt()
      .setExpirationTime('1h')
      .sign(await importPKCS8(this.account.privateKey, 'RS256'));
    const response = await this.request(TOKEN_URL, {
      method: 'POST',
      body: new URLSearchParams({ grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer', assertion }),
      signal: AbortSignal.timeout(10_000),
    });
    if (!response.ok) throw new PushError(response.status);
    return ((await response.json()) as { access_token: string }).access_token;
  }
}

/** Carries only the status: the answer of Firebase can repeat the device token. */
export class PushError extends Error {
  override readonly name = 'PushError';
  readonly code: string;

  constructor(status: number) {
    super('Push message was not accepted');
    this.code = `HTTP ${status}`;
  }
}
