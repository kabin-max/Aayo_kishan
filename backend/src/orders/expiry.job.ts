import { Injectable, Logger, type OnApplicationBootstrap, type OnModuleDestroy } from '@nestjs/common';
import { describeError } from '../common/error.filter.js';
import { AppConfig } from '../config/config.js';
import { Database } from '../database/database.js';
import { Notifier } from '../notifications/notifier.js';
import type { OrderEvent } from '../notifications/push.js';

/**
 * Closes requests that nobody answered, and tells the buyers of those and of
 * requests cancelled because the Kisan team removed the listing. Several
 * servers may run it: the database hands each order to only one of them.
 */
@Injectable()
export class ExpiryJob implements OnApplicationBootstrap, OnModuleDestroy {
  private readonly logger = new Logger('ExpiryJob');
  private timer?: NodeJS.Timeout;
  private running = false;

  constructor(
    private readonly config: AppConfig,
    private readonly db: Database,
    private readonly notifier: Notifier,
  ) {}

  onApplicationBootstrap(): void {
    this.timer = setInterval(() => this.tick(), this.config.expiryJobSeconds * 1000);
    this.tick();
  }

  onModuleDestroy(): void {
    clearInterval(this.timer);
  }

  private tick(): void {
    if (this.running) return;
    this.running = true;
    this.db.inBackground('Expiry job', async () => {
      try {
        await this.run();
      } finally {
        this.running = false;
      }
    });
  }

  /** The two tasks are independent: when one fails, the other still runs. */
  async run(): Promise<void> {
    await Promise.all([
      this.tellAbout('expired', 'select id from app.expire_orders() as id'),
      this.tellAbout('listing_removed', 'select id from app.take_hidden_orders() as id'),
    ]);
  }

  /** The function returns each order only once, so each buyer is told once. */
  private async tellAbout(event: OrderEvent, sql: string): Promise<void> {
    try {
      const rows = await this.db.asNobody((tx) => tx.query<{ id: string }>(sql));
      for (const { id } of rows) this.notifier.orderChanged(id, event);
      if (rows.length > 0) this.logger.log(`${rows.length} orders: ${event}`);
    } catch (error) {
      this.logger.error(`Task "${event}" failed: ${describeError(error)}`);
    }
  }
}
