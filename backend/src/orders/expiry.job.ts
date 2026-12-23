import { Injectable, Logger, type OnApplicationBootstrap, type OnModuleDestroy } from '@nestjs/common';
import { AppConfig } from '../config/config.js';
import { Database } from '../database/database.js';
import { Notifier } from '../notifications/notifier.js';

/**
 * Closes requests that nobody answered and tells the consumer. Several servers
 * may run it: the database hands each order to only one of them.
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

  async run(): Promise<void> {
    const rows = await this.db.asNobody((tx) =>
      tx.query<{ id: string }>('select id from app.expire_orders() as id'),
    );
    for (const { id } of rows) this.notifier.orderChanged(id, 'expired');
    if (rows.length > 0) this.logger.log(`Expired ${rows.length} unanswered requests`);
  }
}
