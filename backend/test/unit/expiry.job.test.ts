import assert from 'node:assert/strict';
import { test } from 'node:test';
import { Logger } from '@nestjs/common';
import type { AppConfig } from '../../src/config/config.js';
import type { Database, Queryable } from '../../src/database/database.js';
import type { Notifier } from '../../src/notifications/notifier.js';
import { ExpiryJob } from '../../src/orders/expiry.job.js';

Logger.overrideLogger(false);

/** Runs the job with a database in which one function fails. */
async function runWithout(broken: string): Promise<string[]> {
  const told: string[] = [];
  const query = async (sql: string) => {
    if (sql.includes(broken)) throw new Error('down');
    return [{ id: 'order-1' }];
  };
  const db = { asNobody: <T>(work: (tx: Queryable) => Promise<T>) => work({ query } as Queryable) };
  const notifier = { orderChanged: (id: string, event: string) => void told.push(`${id} ${event}`) };
  await new ExpiryJob({} as AppConfig, db as Database, notifier as Notifier).run();
  return told;
}

test('when one part of the job fails, the other still runs', async () => {
  assert.deepEqual(await runWithout('app.expire_orders'), ['order-1 listing_removed']);
  assert.deepEqual(await runWithout('app.take_hidden_orders'), ['order-1 expired']);
});
