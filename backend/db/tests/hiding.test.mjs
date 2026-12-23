import assert from 'node:assert/strict';
import { before, test } from 'node:test';
import pg from 'pg';
import { fails, open } from './helpers.mjs';

const { owner, as, urls, makeUser, makeListing, makeSession, registerToken, request, act, makeOverdue, statusOf, stockOf } =
  open(import.meta.url);
let farmer, buyers;
const HIDE = "update listings set status = 'hidden' where id = $1";
const hide = (listing) => owner(HIDE, [listing]);
const take = async () => (await as(null, 'select app.take_hidden_orders() as id')).map((row) => row.id);
const expire = async () => (await as(null, 'select app.expire_orders() as id')).map((row) => row.id);

before(async () => {
  farmer = await makeUser('farmer');
  buyers = await Promise.all([1, 2, 3, 4, 5].map(() => makeUser('consumer')));
});

/** Two transactions at once: the second must wait for the first, then gets its answer. */
async function secondWaits(first, second) {
  const clients = [first, second].map(({ url }) => new pg.Client({ connectionString: url }));
  await Promise.all(clients.map((client) => client.connect()));
  try {
    for (const [i, { user }] of [first, second].entries()) {
      await clients[i].query('begin');
      if (user) await clients[i].query("select set_config('app.user_id', $1, true)", [user]);
    }
    const [{ pid }] = (await clients[1].query('select pg_backend_pid() as pid')).rows;
    await clients[0].query(first.sql, first.params);
    const answer = clients[1].query(second.sql, second.params).then(() => 'done', (error) => error.message);
    for (let i = 0; (await owner('select cardinality(pg_blocking_pids($1)) as n', [pid]))[0].n === 0; i++) {
      assert.ok(i < 200, 'the second transaction did not wait');
      await new Promise((resolve) => setTimeout(resolve, 10));
    }
    await clients[0].query('commit');
    const result = await answer;
    await clients[1].query(result === 'done' ? 'commit' : 'rollback');
    return result;
  } finally {
    await Promise.all(clients.map((client) => client.end()));
  }
}
const hiding = (listing) => ({ url: urls.ownerUrl, sql: HIDE, params: [listing] });
const calling = (user, sql, ...params) => ({ url: urls.apiUrl, user, sql, params });

test('hiding cancels waiting requests only, in the same transaction', async () => {
  const listing = await makeListing(farmer, { kg: 100 });
  const [waiting, accepted, declined, cancelled, overdue] = await Promise.all(buyers.map((buyer) => request(buyer, listing)));
  await act(farmer, 'accept', accepted);
  await act(farmer, 'decline', declined);
  await act(buyers[3], 'cancel', cancelled);
  await makeOverdue(overdue);
  const elsewhere = await request(buyers[0], await makeListing(farmer));

  await hide(listing);
  assert.deepEqual(await Promise.all([waiting, accepted, declined, cancelled, elsewhere].map(statusOf)),
    ['cancelled', 'accepted', 'declined', 'cancelled', 'requested']);
  assert.equal((await as(buyers[0], 'select status from app.get_order($1)', [waiting]))[0].status, 'cancelled');
  assert.equal((await as(buyers[4], 'select status from app.get_order($1)', [overdue]))[0].status, 'expired');
  assert.equal((await as(buyers[1], 'select * from app.get_order_contact($1)', [accepted])).length, 1);
  assert.deepEqual(await stockOf(listing), [95, 'hidden']);

  assert.deepEqual(await take(), [waiting]); // not the one its buyer cancelled
  assert.deepEqual(await expire(), [overdue]);
  assert.deepEqual([await take(), await expire()], [[], []]);
  await fails(act(farmer, 'accept', waiting), 'invalid_status');
  await fails(act(farmer, 'accept', overdue), 'order_expired');
  await fails(request(buyers[0], listing), 'listing_unavailable');
  await act(farmer, 'complete', accepted);
});

test('every route to hidden counts: from closed, together with other changes, many at once', async () => {
  const [closed, edited, third] = [await makeListing(farmer), await makeListing(farmer), await makeListing(farmer)];
  const orders = [await request(buyers[0], closed), await request(buyers[0], edited), await request(buyers[1], third)];
  await as(farmer, 'select app.close_listing($1)', [closed]);
  assert.equal(await statusOf(orders[0]), 'requested'); // closing leaves requests waiting
  await owner("update listings set status = 'hidden', price_per_kg = 1 where id = any($1)", [[closed, edited, third]]);
  assert.deepEqual(await Promise.all(orders.map(statusOf)), ['cancelled', 'cancelled', 'cancelled']);
  assert.deepEqual((await take()).sort(), [...orders].sort());
});

test('a hidden listing cannot be accepted even if its request was not cancelled', async () => {
  const listing = await makeListing(farmer);
  const order = await request(buyers[0], listing);
  await owner('alter table listings disable trigger cancel_hidden_requests');
  await hide(listing).finally(() => owner('alter table listings enable trigger cancel_hidden_requests'));
  await fails(act(farmer, 'accept', order), 'listing_unavailable');
  assert.deepEqual(await stockOf(listing), [10, 'hidden']);
});

test('a rolled back hide leaves everything as it was', async () => {
  const listing = await makeListing(farmer);
  const order = await request(buyers[0], listing);
  await assert.rejects(owner(`do $$ begin update listings set status = 'hidden' where id = '${listing}'; raise 'stop'; end $$`), /stop/);
  assert.deepEqual([await statusOf(order), await take()], ['requested', []]);
});

test('hiding with an old snapshot is refused, because it could miss a new request', async () => {
  const listing = await makeListing(farmer);
  const client = new pg.Client({ connectionString: urls.ownerUrl });
  await client.connect();
  try {
    await client.query('begin isolation level repeatable read');
    await assert.rejects(client.query(HIDE, [listing]), /READ COMMITTED/);
    await client.query('rollback');
  } finally {
    await client.end();
  }
  assert.deepEqual(await stockOf(listing), [10, 'active']);
});

test('two jobs at once, and a crashed one: each order is told once', async () => {
  const listing = await makeListing(farmer, { kg: 100 });
  const orders = await Promise.all(buyers.map((buyer) => request(buyer, listing)));
  await hide(listing);
  const client = new pg.Client({ connectionString: urls.apiUrl });
  await client.connect();
  try {
    await client.query('begin');
    assert.equal((await client.query('select app.take_hidden_orders()')).rowCount, 5);
    assert.deepEqual(await take(), []); // skips, does not wait
    await client.query('rollback');
  } finally {
    await client.end();
  }
  const runs = await Promise.all([take(), take(), take()]);
  assert.deepEqual(runs.flat().sort(), [...orders].sort());
});

test('listing_removed reaches the buyer, and only for these orders', async () => {
  const listing = await makeListing(farmer, { kg: 100 });
  const [removed, own, open] = await Promise.all(buyers.slice(0, 3).map((buyer) => request(buyer, listing)));
  await registerToken(farmer, await makeSession(farmer), 'farmer-phone');
  for (const i of [0, 1, 2]) await registerToken(buyers[i], await makeSession(buyers[i]), `buyer-${i}`);
  const targets = async (order, event, user = null) =>
    (await as(user, 'select token from app.notification_targets($1, $2)', [order, event])).map((row) => row.token);
  assert.deepEqual(await targets(open, 'listing_removed'), []);
  await act(buyers[1], 'cancel', own);
  await hide(listing);
  assert.deepEqual(await targets(removed, 'listing_removed'), ['buyer-0']);
  assert.deepEqual(await targets(removed, 'cancelled'), []);
  assert.deepEqual(await targets(own, 'cancelled'), ['farmer-phone']);
  assert.deepEqual(await targets(own, 'listing_removed'), []);
  assert.deepEqual(await targets(removed, 'listing_removed', buyers[4]), []);
});

test('hide against accept: whoever is first decides, and the other waits', async () => {
  let listing = await makeListing(farmer);
  let order = await request(buyers[0], listing);
  const accept = () => calling(farmer, 'select app.accept_order($1)', order);
  assert.equal(await secondWaits(hiding(listing), accept()), 'invalid_status');
  assert.deepEqual([await statusOf(order), await stockOf(listing)], ['cancelled', [10, 'hidden']]);

  listing = await makeListing(farmer);
  order = await request(buyers[0], listing);
  assert.equal(await secondWaits(accept(), hiding(listing)), 'done');
  assert.deepEqual([await statusOf(order), await stockOf(listing)], ['accepted', [5, 'hidden']]);
});

test('hide against a new request: refused, or cancelled along with the rest', async () => {
  const send = (listing) => calling(buyers[0], 'select app.request_order(gen_random_uuid(), $1, 1)', listing);
  const statuses = async (listing) =>
    (await owner('select status, listing_removed from orders where listing_id = $1', [listing]));
  let listing = await makeListing(farmer);
  assert.equal(await secondWaits(hiding(listing), send(listing)), 'listing_unavailable');
  assert.deepEqual(await statuses(listing), []);

  listing = await makeListing(farmer);
  assert.equal(await secondWaits(send(listing), hiding(listing)), 'done');
  assert.deepEqual(await statuses(listing), [{ status: 'cancelled', listing_removed: true }]);
});

test("hide against the buyer's own cancel", async () => {
  let listing = await makeListing(farmer);
  let order = await request(buyers[0], listing);
  const cancel = () => calling(buyers[0], 'select app.cancel_order($1)', order);
  assert.equal(await secondWaits(hiding(listing), cancel()), 'invalid_status');
  await take();
  listing = await makeListing(farmer);
  order = await request(buyers[0], listing);
  assert.equal(await secondWaits(cancel(), hiding(listing)), 'done');
  assert.deepEqual([await statusOf(order), await take()], ['cancelled', []]);
});

test('everything at once: no deadlock, and no request left waiting on a hidden listing', async () => {
  const expected = new Set(['invalid_status', 'order_expired', 'listing_unavailable', 'insufficient_stock', 'duplicate_request']);
  const crowd = await Promise.all(Array.from({ length: 12 }, () => makeUser('consumer')));
  for (let round = 0; round < 12; round++) {
    const seller = await makeUser('farmer');
    const listing = await makeListing(seller, { kg: 10 });
    const people = crowd.slice(0, 6);
    const orders = await Promise.all(people.map((buyer) => request(buyer, listing, 5)));
    await makeOverdue(orders[5]);
    const results = await Promise.allSettled([
      act(seller, 'accept', orders[0]), act(seller, 'accept', orders[1]), act(seller, 'decline', orders[2]),
      act(people[3], 'cancel', orders[3]), request(people[5], listing, 1), hide(listing),
      request(crowd[6 + (round % 6)], listing, 1), expire(), take()]);
    for (const { reason } of results) assert.ok(!reason || expected.has(reason.message), reason?.message);
    assert.deepEqual(await owner(`select id from orders where listing_id = $1 and status = 'requested'
      and expires_at > now()`, [listing]), []);
    const [{ sold }] = await owner(`select coalesce(sum(quantity_kg), 0)::float8 as sold from orders
      where listing_id = $1 and status = 'accepted'`, [listing]);
    assert.deepEqual(await stockOf(listing), [10 - sold, 'hidden']);
  }
});
