import { Injectable, Logger, type OnApplicationShutdown, type OnModuleInit } from '@nestjs/common';
import pg from 'pg';
import { describeError } from '../common/error.filter.js';
import { AppConfig, SettingsError } from '../config/config.js';

export interface Queryable {
  query<R>(sql: string, params?: unknown[]): Promise<R[]>;
}

const RETRYABLE = new Set(['40001', '40P01']); // serialization failure, deadlock

/**
 * Runs every statement inside a transaction that knows who is signed in, so
 * that PostgreSQL's row-level security decides what the user can reach.
 */
@Injectable()
export class Database implements OnModuleInit, OnApplicationShutdown {
  private readonly logger = new Logger('Database');
  private readonly pool: pg.Pool;
  private readonly background = new Set<Promise<void>>();

  constructor(config: AppConfig) {
    this.pool = new pg.Pool({
      connectionString: config.databaseUrl,
      max: config.databasePoolSize,
      connectionTimeoutMillis: 5_000,
      idleTimeoutMillis: 30_000,
      statement_timeout: 10_000,
      idle_in_transaction_session_timeout: 15_000,
      options: '-c timezone=UTC',
      types: { getTypeParser },
    });
    // Without a listener, a lost idle connection would end the process.
    this.pool.on('error', (error) => this.logger.warn(`Idle connection lost: ${describeError(error)}`));
  }

  /** Refuses to run as the owner or a superuser, whom the access rules do not bind. */
  async onModuleInit(): Promise<void> {
    const [role] = await this.asNobody((tx) =>
      tx.query<{ unsafe: boolean }>(
        `select rolsuper or rolbypassrls or exists (
                  select 1 from pg_tables
                   where schemaname in ('public', 'private') and pg_has_role(tableowner, 'member')) as unsafe
           from pg_roles where rolname = current_user`,
      ),
    );
    if (role?.unsafe !== false) {
      throw new SettingsError('DATABASE_URL must use the limited role kisan_api, not the owner or a superuser');
    }
  }

  asUser<T>(userId: string, work: (tx: Queryable) => Promise<T>): Promise<T> {
    return this.transaction(userId, work);
  }

  /** For login and scheduled jobs, where nobody is signed in. */
  asNobody<T>(work: (tx: Queryable) => Promise<T>): Promise<T> {
    return this.transaction(null, work);
  }

  /** Runs work after the response. It cannot fail a request, and shutdown waits for it. */
  inBackground(name: string, work: () => Promise<void>): void {
    const task = work()
      .catch((error) => this.logger.error(`${name} failed: ${describeError(error)}`))
      .finally(() => this.background.delete(task));
    this.background.add(task);
  }

  /** Waits until all background work is done. */
  async settled(): Promise<void> {
    while (this.background.size > 0) await Promise.all(this.background);
  }

  async onApplicationShutdown(): Promise<void> {
    await this.settled();
    await this.pool.end();
  }

  private async transaction<T>(userId: string | null, work: (tx: Queryable) => Promise<T>): Promise<T> {
    for (let attempt = 1; ; attempt++) {
      try {
        return await this.attempt(userId, work);
      } catch (error) {
        if (attempt >= 3 || !RETRYABLE.has((error as { code?: string }).code ?? '')) throw error;
      }
    }
  }

  private async attempt<T>(userId: string | null, work: (tx: Queryable) => Promise<T>): Promise<T> {
    const client = await this.pool.connect();
    let broken = false;
    try {
      await client.query('begin');
      await client.query("select set_config('app.user_id', $1, true)", [userId ?? '']);
      const result = await work({
        query: async (sql, params) => (await client.query(sql, params)).rows,
      });
      await client.query('commit');
      return result;
    } catch (error) {
      await client.query('rollback').catch(() => {
        broken = true;
      });
      throw error;
    } finally {
      client.release(broken);
    }
  }
}

/** Numbers instead of text for amounts, and ISO text for times. */
function getTypeParser(oid: number, format?: 'text' | 'binary'): (value: string) => unknown {
  const { NUMERIC, INT8, TIMESTAMPTZ, DATE } = pg.types.builtins;
  if (oid === NUMERIC || oid === INT8) return Number;
  if (oid === DATE) return (value) => value;
  if (oid === TIMESTAMPTZ) return (value) => value.replace(' ', 'T').replace(/\+00$/, 'Z');
  return pg.types.getTypeParser(oid, format as 'text');
}
