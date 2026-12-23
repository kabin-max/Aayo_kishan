import { Logger } from '@nestjs/common';
import type { AppConfig } from '../config/config.js';

export const SMS_SENDER = Symbol('SmsSender');

export interface SmsSender {
  send(phone: string, text: string): Promise<void>;
}

/** Sends nothing. Settings refuse it in production, and so does this class. */
export class DevelopmentSmsSender implements SmsSender {
  private readonly logger = new Logger('Sms');

  constructor(config: AppConfig) {
    if (config.production) throw new Error('The development SMS sender must not run in production');
    if (!config.otpTestCode) {
      this.logger.warn('No SMS is sent. Set OTP_TEST_CODE to be able to sign in.');
    }
  }

  async send(): Promise<void> {
    this.logger.log('Login code requested; no SMS sent in development');
  }
}
