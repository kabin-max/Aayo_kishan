import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { basename } from 'node:path';
import { after } from 'node:test';
import { fileURLToPath } from 'node:url';
import pg from 'pg';

/** Pools for the calling test file's own database, and shortcuts to make people and goods. */
export function open(testUrl) {
  const urls = JSON.parse(process.env.KISAN_TEST_DATABASES)[basename(fileURLToPath(testUrl))];
  const api = new pg.Pool({ connectionString: urls.apiUrl, max: 8 });
  const ownerPool = new pg.Pool({ connectionString: urls.ownerUrl, max: 2 });
  after(() => Promise.all([api.end(), ownerPool.end()]));

  const owner = async (sql, params) => (await ownerPool.query(sql, params)).rows;

  /** One request as the API makes it: a transaction as kisan_api for one user. */
  async function as(user, sql, params) {
    const client = await api.connect();
    try {
      await client.query('begin');
      await client.query("select set_config('app.user_id', $1, true)", [user ?? '']);
      const { rows } = await client.query(sql, params);
      await client.query('commit');
      return rows;
    } catch (error) {
      await client.query('rollback');
      throw error;
    } finally {
      client.release();
    }
  }

  let lastPhone = 9800000000;
  const newPhone = () => `+977${++lastPhone}`;

  async function makeUser(role, { name = `Test ${role}`, suspended = false } = {}) {
    const [{ id }] = await owner('insert into private.accounts (phone) values ($1) returning id', [newPhone()]);
    await as(id, "select app.create_profile($1, $2, 'Kavre', 'Banepa', 'ne')", [role, name]);
    if (suspended) await suspend(id);
    return id;
  }
  const suspend = (id) => owner('update profiles set is_suspended = true where id = $1', [id]);

  const listingArgs = (farmer, o = {}) => [
    o.id ?? randomUUID(), o.type ?? 1, o.kg ?? 10, o.price ?? 80, o.photo ?? `${farmer}/${randomUUID()}.webp`,
    o.district ?? 'Kavre', o.municipality ?? 'Banepa',
    o.lat === undefined ? 27.6298 : o.lat, o.lng === undefined ? 85.5214 : o.lng,
    o.until ?? new Date(Date.now() + 5 * 86400000).toISOString().slice(0, 10)];
  const createListing = 'select app.create_listing($1, $2, $3, $4, $5, $6, $7, $8, $9, $10) as id';
  const makeListing = async (farmer, options) => (await as(farmer, createListing, listingArgs(farmer, options)))[0].id;

  const request = async (consumer, listing, kg = 5, id = randomUUID()) =>
    (await as(consumer, 'select app.request_order($1, $2, $3) as id', [id, listing, kg]))[0].id;
  const makeSession = async (user) =>
    (await as(null, "select * from app.session_create($1, $2, 'device')", [user, randomUUID()]))[0].session_id;
  const registerToken = (user, session, token, platform = 'android') =>
    as(user, 'select app.register_device_token($1, $2, $3)', [session, token, platform]);
  const act = (user, action, order) => as(user, `select app.${action}_order($1)`, [order]);
  const makeOverdue = (order) =>
    owner("update orders set expires_at = now() - interval '1 minute' where id = $1", [order]);
  const statusOf = async (order) => (await owner('select status from orders where id = $1', [order]))[0].status;
  const stockOf = async (listing) => {
    const [row] = await owner('select quantity_remaining_kg, status from listings where id = $1', [listing]);
    return [Number(row.quantity_remaining_kg), row.status];
  };

  return { api, owner, as, urls, newPhone, makeUser, suspend, createListing, listingArgs, makeListing,
    makeSession, registerToken, request, act, makeOverdue, statusOf, stockOf };
}

export const fails = (promise, code) =>
  assert.rejects(promise, (error) => {
    assert.deepEqual([error.code, error.message], ['P0001', code]);
    return true;
  });

/** Refused by PostgreSQL itself: no right to the table, column or function. */
export const denied = (promise) =>
  assert.rejects(promise, (error) => {
    assert.equal(error.code, '42501', error.message);
    return true;
  });
