import assert from 'node:assert/strict';
import { before, test } from 'node:test';
import pg from 'pg';
import { denied, fails, open } from './helpers.mjs';

const { api, owner, as, urls, makeUser, suspend, createListing, listingArgs, makeListing, makeSession, registerToken, request, act } =
  open(import.meta.url);
let farmer, consumer, stranger, listing, order;

before(async () => {
  [farmer, consumer, stranger] = [await makeUser('farmer'), await makeUser('consumer'), await makeUser('consumer')];
  listing = await makeListing(farmer);
  order = await request(consumer, listing);
});

test('kisan_api is a limited role and owns nothing', async () => {
  const [role] = await as(null, `select rolsuper, rolbypassrls, rolcreaterole, rolcreatedb,
    (select count(*)::int from pg_class where relowner = r.oid) as tables,
    (select count(*)::int from pg_proc where proowner = r.oid) as functions
    from pg_roles r where rolname = current_user`);
  assert.deepEqual(role, { rolsuper: false, rolbypassrls: false, rolcreaterole: false, rolcreatedb: false, tables: 0, functions: 0 });
  await denied(as(farmer, 'create table public.mine (id int)'));
  await denied(as(farmer, 'create temp table mine (id int)'));
  await denied(as(farmer, 'set local role kisan_owner'));
  await denied(as(farmer, 'alter table public.profiles disable row level security'));
  await denied(as(farmer, 'select * from migrations.applied'));
});

test('every table has row-level security', async () => {
  const open = await owner(`select oid::regclass::text as name from pg_class
    where relkind in ('r', 'p') and relnamespace in ('public'::regnamespace, 'private'::regnamespace) and not relrowsecurity`);
  assert.deepEqual(open, []);
});

test('functions: fixed search_path, nothing for public, only app functions for kisan_api', async () => {
  const functions = await owner(`select p.oid::regprocedure::text as name, n.nspname as schema, p.prosecdef,
      coalesce(p.proconfig::text like '%search_path=%', false) as fixed,
      has_function_privilege('kisan_api', p.oid, 'execute') as api,
      exists (select 1 from aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) where grantee = 0) as everyone
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname in ('app', 'private', 'public')`);
  assert.ok(functions.length > 30);
  assert.deepEqual(functions.filter((f) => !f.fixed || f.everyone), []);
  assert.deepEqual(functions.filter((f) => f.api !== (f.schema === 'app')), []);
});

test('private tables cannot be reached', async () => {
  for (const table of ['accounts', 'otp_codes', 'otp_requests', 'trusted_devices', 'sessions', 'used_refresh_hashes']) {
    await denied(as(farmer, `select * from private.${table}`));
  }
});

test('tables served by functions cannot be reached directly', async () => {
  for (const table of ['orders', 'reviews', 'reports', 'search_events']) {
    await denied(as(consumer, `select * from ${table}`));
    await denied(as(consumer, `delete from ${table}`));
  }
  await denied(as(consumer, "update orders set status = 'completed'"));
  await denied(as(consumer, `insert into orders (listing_id, consumer_id, farmer_id, quantity_kg, price_per_kg)
    values ($1, $2, $3, 1, 1)`, [listing, consumer, farmer]));
  await denied(as(consumer, 'insert into reviews (order_id, farmer_id, rating) values ($1, $2, 5)', [order, farmer]));
});

test('order and report policies hold even if someone grants the tables', async () => {
  await owner('grant select on orders, reports, reviews, search_events to kisan_api');
  try {
    assert.equal((await as(consumer, 'select id from orders')).length, 1);
    assert.equal((await as(farmer, 'select id from orders')).length, 1);
    await as(consumer, "select app.create_report('user', $1, 'spam')", [farmer]);
    assert.equal((await as(consumer, 'select id from reports')).length, 1);
    for (const table of ['orders', 'reports']) {
      assert.deepEqual(await as(stranger, `select id from ${table}`), []);
      assert.deepEqual(await as(null, `select id from ${table}`), []);
    }
    for (const table of ['reviews', 'search_events']) {
      assert.deepEqual(await as(consumer, `select * from ${table}`), []);
    }
  } finally {
    await owner('revoke select on orders, reports, reviews, search_events from kisan_api');
  }
});

test('profiles: only the own row, and only harmless columns', async () => {
  assert.deepEqual((await as(farmer, 'select id from profiles')).map((r) => r.id), [farmer]);
  assert.deepEqual(await as(null, 'select id from profiles'), []);
  assert.deepEqual(await as(consumer, 'select phone from profiles where id = $1', [farmer]), []);
  assert.deepEqual(await as(consumer, "update profiles set full_name = 'x' where id = $1 returning id", [farmer]), []);
  assert.equal((await as(farmer, "update profiles set full_name = 'Ram', language = 'en' returning full_name"))[0].full_name, 'Ram');
  for (const change of ["role = 'admin'", "phone = '+9779811111111'", 'is_suspended = false', `id = '${consumer}'`]) {
    await denied(as(farmer, `update profiles set ${change}`));
  }
  await denied(as(farmer, 'delete from profiles'));
  await denied(as(farmer, "insert into profiles (id, role, full_name, phone, district, municipality) values ($1, 'admin', 'x', 'x', 'x', 'x')", [farmer]));
  await assert.rejects(as(farmer, "update profiles set full_name = '  '"), { code: '23514' });
});

test('listings: own rows only, never a position, never a direct write', async () => {
  assert.equal((await as(farmer, 'select id, status from listings')).length, 1);
  assert.deepEqual(await as(consumer, 'select id from listings'), []);
  for (const column of ['lat', 'lng', 'grid_lat', 'grid_lng', '*']) {
    await denied(as(farmer, `select ${column} from listings`));
  }
  await denied(as(farmer, 'select id from listings where lat > 0'));
  await denied(as(farmer, 'update listings set quantity_remaining_kg = 99'));
  await denied(as(farmer, "update listings set status = 'active'"));
  await denied(as(farmer, 'delete from listings'));
});

test('produce types: readable when signed in, never writable', async () => {
  assert.equal((await as(consumer, 'select id from produce_types')).length, 24);
  assert.deepEqual(await as(null, 'select id from produce_types'), []);
  await denied(as(farmer, "update produce_types set name_en = 'x'"));
  await denied(as(farmer, "insert into produce_types values (99, 'x', 'x', 'other')"));
});

test('push tokens: registered through the function only, own rows readable and removable', async () => {
  const [mine, theirs] = [await makeSession(farmer), await makeSession(consumer)];
  await registerToken(farmer, mine, 'phone-1');
  await registerToken(farmer, mine, 'phone-1', 'ios');
  assert.deepEqual(await as(farmer, 'select token, platform from device_tokens'), [{ token: 'phone-1', platform: 'ios' }]);
  assert.deepEqual(await as(consumer, 'select token from device_tokens'), []);
  assert.deepEqual(await as(consumer, 'delete from device_tokens returning token'), []);
  await denied(as(farmer, "insert into device_tokens (token, user_id, session_id, platform) values ('x', $1, $2, 'ios')", [farmer, mine]));
  await denied(as(farmer, "update device_tokens set platform = 'android'"));

  await fails(registerToken(consumer, mine, 'phone-2'), 'unauthenticated'); // somebody else's session
  await fails(registerToken(consumer, null, 'phone-2'), 'unauthenticated');
  for (const [token, platform] of [[' ', 'ios'], [null, 'ios'], ['x'.repeat(1001), 'ios'], ['x', 'web'], ['x', null]]) {
    await fails(as(farmer, 'select app.register_device_token($1, $2, $3)', [mine, token, platform]), 'validation_failed');
  }
  await registerToken(consumer, theirs, 'phone-1'); // the phone changed hands
  assert.deepEqual(await owner('select user_id, session_id from device_tokens'), [{ user_id: consumer, session_id: theirs }]);
  assert.deepEqual(await as(consumer, 'delete from device_tokens where token = $1 returning token', ['phone-1']), [{ token: 'phone-1' }]);
});

test('push tokens: the newest 10 per account stay, also in parallel', async () => {
  const user = await makeUser('farmer');
  const session = await makeSession(user);
  const others = await makeSession(stranger);
  await registerToken(stranger, others, 'untouched');
  for (let i = 0; i < 9; i++) await registerToken(user, session, `t${i}`);
  await registerToken(user, session, 't0'); // renewed, so no longer the oldest
  await Promise.all([9, 10, 11].map((i) => registerToken(user, session, `t${i}`)));
  const left = (await as(user, 'select token from device_tokens')).map((row) => row.token);
  assert.equal(left.length, 10);
  assert.deepEqual(['t0', 't1', 't2', 't3', 't11'].map((t) => left.includes(t)), [true, false, false, true, true]);
  assert.equal((await as(stranger, 'select token from device_tokens')).length, 1);
});

test('without a signed-in user every user function refuses', async () => {
  for (const call of ["create_profile('farmer', 'a', 'a', 'a', 'ne')", `close_listing('${listing}')`,
    'browse_listings(null, null, null, null, null, null, null, 20)', `get_listing('${listing}')`,
    'my_listings(null, null, 20)', `request_order('${listing}', '${listing}', 1)`, `accept_order('${order}')`,
    `decline_order('${order}')`, `cancel_order('${order}')`, `complete_order('${order}')`,
    'my_orders(null, null, 20)', `get_order('${order}')`, `create_review('${order}', 5, null)`,
    `create_report('user', '${farmer}', 'x')`, "log_event('view', 1, null)",
    `register_device_token('${listing}', 'token', 'ios')`]) {
    await fails(as(null, `select * from app.${call}`), 'unauthenticated');
  }
  await fails(as(null, createListing, listingArgs(farmer)), 'unauthenticated');
  assert.deepEqual(await as(null, 'select * from app.get_order_contact($1)', [order]), []);
});

test('a pooled connection does not keep the identity', async () => {
  const pool = new pg.Pool({ connectionString: urls.apiUrl, max: 1 });
  const client = await pool.connect();
  const who = async () => (await client.query('select app.current_user_id() as id, pg_backend_pid() as pid')).rows[0];
  try {
    const pids = new Set();
    for (const end of ['commit', 'rollback']) {
      await client.query('begin');
      await client.query("select set_config('app.user_id', $1, true)", [farmer]);
      const inside = await who();
      assert.equal(inside.id, farmer);
      await client.query(end);
      const outside = await who();
      assert.equal(outside.id, null);
      assert.equal((await client.query('select id from profiles')).rowCount, 0);
      pids.add(inside.pid).add(outside.pid);
    }
    assert.equal(pids.size, 1);
  } finally {
    client.release();
    await pool.end();
  }
});

test('mixed users on few connections never see each other', async () => {
  const users = [farmer, consumer, stranger];
  await Promise.all(Array.from({ length: 60 }, async (_, i) => {
    const me = users[i % 3];
    assert.deepEqual(await as(me, 'select id from profiles'), [{ id: me }]);
  }));
  assert.ok(api.totalCount <= 8);
});

test('suspended users read but do not write', async () => {
  const [badFarmer, badConsumer] = [await makeUser('farmer'), await makeUser('consumer')];
  const theirs = await makeListing(badFarmer);
  const open = await request(stranger, theirs);
  const placed = await request(badConsumer, listing);
  await suspend(badFarmer);
  await suspend(badConsumer);

  await fails(as(badFarmer, createListing, listingArgs(badFarmer)), 'suspended');
  await fails(as(badFarmer, 'select app.close_listing($1)', [theirs]), 'suspended');
  for (const action of ['accept', 'decline', 'complete']) await fails(act(badFarmer, action, open), 'suspended');
  await fails(request(badConsumer, listing), 'suspended');
  await fails(act(badConsumer, 'cancel', placed), 'suspended');
  await fails(as(badConsumer, "select app.create_review($1, 5, '')", [placed]), 'suspended');
  await fails(as(badConsumer, "select app.create_report('user', $1, 'x')", [farmer]), 'suspended');
  await fails(as(badConsumer, "select app.log_event('view', 1, null)"), 'suspended');
  await fails(as(badConsumer, "update profiles set full_name = 'x'"), 'suspended');
  await fails(registerToken(badConsumer, await makeSession(badConsumer), 't'), 'suspended');
  assert.equal((await as(badConsumer, 'select * from app.my_orders(null, null, 20)')).length, 1);

  // Their listings leave the feed and cannot be bought.
  const feed = await as(consumer, 'select id from app.browse_listings(null, null, null, null, null, null, null, 50)');
  assert.ok(!feed.some((row) => row.id === theirs));
  await fails(as(consumer, 'select * from app.get_listing($1)', [theirs]), 'not_found');
  await fails(request(consumer, theirs), 'listing_unavailable');

  // Accepted after the suspension: a suspended buyer still learns no phone or position.
  await act(farmer, 'accept', placed);
  assert.deepEqual(await as(badConsumer, 'select * from app.get_order_contact($1)', [placed]), []);
});
