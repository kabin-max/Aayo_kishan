import { createHmac, randomBytes, randomInt } from 'node:crypto';
import { Injectable } from '@nestjs/common';
import { AppConfig } from '../config/config.js';

/** Makes codes and tokens, and the keyed hashes the database keeps instead. */
@Injectable()
export class Secrets {
  constructor(private readonly config: AppConfig) {}

  newCode(): string {
    return this.config.otpTestCode ?? String(randomInt(0, 1_000_000)).padStart(6, '0');
  }

  /** For refresh and device tokens. */
  newToken(): string {
    return randomBytes(32).toString('base64url');
  }

  /**
   * Tied to the device, so that a code only works where it was asked for. The
   * database ties it to its challenge, and with that to the phone number.
   */
  hashCode(deviceId: string, code: string): string {
    return this.hash('code', `${code}:${deviceId}`);
  }

  hashDevice(deviceId: string): string {
    return this.hash('device', deviceId);
  }

  hashDeviceToken(token: string): string {
    return this.hash('device-token', token);
  }

  hashRefreshToken(token: string): string {
    return this.hash('refresh', token);
  }

  private hash(purpose: string, value: string): string {
    return createHmac('sha256', this.config.otpSecret).update(`${purpose}:${value}`).digest('hex');
  }
}
