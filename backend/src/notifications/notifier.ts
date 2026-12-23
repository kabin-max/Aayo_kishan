import { Inject, Injectable, Logger } from '@nestjs/common';
import { describeError } from '../common/error.filter.js';
import { Database } from '../database/database.js';
import { type OrderEvent, PUSH_SENDER, type PushSender, textFor } from './push.js';

interface Target {
  token: string;
  platform: string;
  language: string;
}

/** Tells the other person about an order. Call it only after the change is committed. */
@Injectable()
export class Notifier {
  private readonly logger = new Logger('Notifier');

  constructor(
    private readonly db: Database,
    @Inject(PUSH_SENDER) private readonly push: PushSender,
  ) {}

  orderChanged(orderId: string, event: OrderEvent): void {
    if (!this.push.enabled) return;
    this.db.inBackground('Notification', () => this.notify(orderId, event));
  }

  private async notify(orderId: string, event: OrderEvent): Promise<void> {
    const targets = await this.db.asNobody((tx) =>
      tx.query<Target>('select token, platform, language from app.notification_targets($1, $2)', [
        orderId,
        event,
      ]),
    );
    const results = await Promise.allSettled(
      targets.map(({ token, language }) =>
        this.push.send({ token, ...textFor(event, language), data: { orderId, event } }),
      ),
    );
    for (const result of results) {
      if (result.status === 'rejected') this.logger.warn(`Push failed: ${describeError(result.reason)}`);
    }
  }
}
