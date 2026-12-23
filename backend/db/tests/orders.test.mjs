import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { before, test } from 'node:test';
import pg from 'pg';
import { fails, open } from './helpers.mjs';

const { owner, as, urls, makeUser, makeListing, makeSession, registerToken, request, act, makeOverdue, statusOf, stockOf } = open(import.meta.url);
let farmer, consumer, other;
const contact = (user, order) => as(user, 'select * from app.get_order_contact($1)', [order]);
const get = async (user, order) => (await as(user, 'select * from app.get_order($1)', [order]))[0];

before(async () => {
  [farmer, consumer, other] = [await makeUser('farmer', { name: 'Gita' }), await makeUser('consumer', { name: 'Hari' }), await makeUser('consumer')];
});

/** An order in the given status, reached through the normal functions. */
async function orderIn(status, options) {
  const listing = await makeListing(await freshFarmer(), options);
  const seller = lastFarmer;
  const order = await request(await freshConsumer(), listing);
  const buyer = lastConsumer;
  if (['accepted', 'completed'].includes(status)) await act(seller, 'accept', order);
  if (status === 'completed') await act(seller, 'complete', order);
  if (status === 'declined') await act(seller, 'decline', order);
  if (status === 'cancelled') await act(buyer, 'cancel', order);
  if (['overdue', 'expired'].includes(status)) await makeOverdue(order);
  if (status === 'expired') await as(null, 'select app.expire_orders()');
  return { order, listing, seller, buyer };
}
let lastFarmer, lastConsumer;
const freshFarmer = async () => (lastFarmer = await makeUser('farmer'));
const freshConsumer = async () => (lastConsumer = await makeUser('consumer'));

test('a request copies the price, leaves the stock and logs demand', async () => {
  const listing = await makeListing(farmer, { kg: 10, price: 80.55 });
  const order = await request(consumer, listing, 2.5);
  await owner('update listings set price_per_kg = 999 where id = $1', [listing]);
  const row = await get(consumer, order);
  assert.deepEqual([row.status, row.price_per_kg, row.subtotal, row.service_fee, row.total].map(String),
    ['requested', '80.55', '201.38', '0.00', '201.38']);
  assert.equal(row.expires_at - row.created_at, 24 * 3600 * 1000);
  assert.deepEqual(await stockOf(listing), [10, 'active']);
  assert.deepEqual(await owner("select produce_type_id, district from search_events where event_type = 'request'"),
    [{ produce_type_id: 1, district: 'Kavre' }]);
});

test('requests that are refused', async () => {
  const listing = await makeListing(farmer, { kg: 10 });
  await fails(request(farmer, listing), 'wrong_role');
  await fails(request(consumer, randomUUID()), 'not_found');
  await fails(request(consumer, listing, 10.01), 'insufficient_stock');
  for (const kg of [0, -1, 'NaN', 'Infinity', 0.001, null]) await fails(as(consumer, 'select app.request_order(gen_random_uuid(), $1, $2)', [listing, kg]), 'validation_failed');
  await fails(request(consumer, listing, 1, null), 'validation_failed');
});

test('one open request per listing, also in parallel', async () => {
  const listing = await makeListing(farmer);
  const results = await Promise.allSettled([1, 2, 3].map(() => request(consumer, listing, 1)));
  const [{ value: order }] = results.filter((r) => r.status === 'fulfilled');
  assert.deepEqual(results.filter((r) => r.status === 'rejected').map((r) => r.reason.message), ['duplicate_request', 'duplicate_request']);
  await act(consumer, 'cancel', order);
  await request(consumer, listing, 1);
});

test('a retry gives the same order, whatever its status', async () => {
  const id = randomUUID();
  const seller = await makeUser('farmer');
  const listing = await makeListing(seller, { kg: 10 });
  assert.deepEqual(await Promise.all([1, 2, 3].map(() => request(consumer, listing, 10, id))), [id, id, id]);
  const same = async () => {
    assert.equal(await request(consumer, listing, 10, id), id);
    assert.deepEqual(await owner('select count(*)::int as n from orders where listing_id = $1', [listing]), [{ n: 1 }]);
  };
  await act(seller, 'accept', id);
  await same(); // although the listing is sold out
  await act(seller, 'complete', id);
  await as(seller, 'select app.close_listing($1)', [listing]);
  await same();
  assert.deepEqual(await stockOf(listing), [0, 'closed']);
});

test("someone else's order id gives not_found, also in a race", async () => {
  const listing = await makeListing(farmer);
  const taken = await request(consumer, listing, 1);
  await fails(request(other, listing, 1, taken), 'not_found');
  for (let i = 0; i < 8; i++) {
    const [fresh, id] = [await makeListing(await makeUser('farmer')), randomUUID()];
    const results = await Promise.allSettled([request(consumer, fresh, 1, id), request(other, fresh, 1, id)]);
    assert.deepEqual(results.filter((r) => r.status === 'rejected').map((r) => r.reason.message), ['not_found']);
  }
});

test('30 requests a day', async () => {
  const [buyer, sellers] = [await makeUser('consumer'), [await makeUser('farmer'), await makeUser('farmer')]];
  const listings = await Promise.all(Array.from({ length: 32 }, (_, i) => makeListing(sellers[i % 2])));
  await Promise.all(listings.slice(0, 29).map((listing) => request(buyer, listing, 1)));
  const last = await Promise.allSettled(listings.slice(29).map((listing) => request(buyer, listing, 1)));
  assert.equal(last.filter((r) => r.status === 'fulfilled').length, 1);
  assert.ok(last.filter((r) => r.status === 'rejected').every((r) => r.reason.message === 'rate_limited'));
});

// Every action from every status. Whatever is not listed as allowed must fail and change nothing.
const actions = { accept: ['seller', 'requested', 'accepted'], decline: ['seller', 'requested', 'declined'],
  cancel: ['buyer', 'requested', 'cancelled'], complete: ['seller', 'accepted', 'completed'] };
for (const [action, [actor, from, to]] of Object.entries(actions)) {
  test(`${action}: only from ${from}, only by the ${actor}`, async () => {
    for (const status of ['requested', 'accepted', 'declined', 'cancelled', 'completed', 'expired', 'overdue']) {
      const o = await orderIn(status);
      const stored = await statusOf(o.order);
      const stock = await stockOf(o.listing);
      await fails(act(o[actor === 'seller' ? 'buyer' : 'seller'], action, o.order), 'forbidden');
      await fails(act(other, action, o.order), 'not_found');
      await fails(act(farmer, action, o.order), 'not_found');
      if (status === from) {
        await act(o[actor], action, o.order);
        assert.equal(await statusOf(o.order), to);
      } else {
        await fails(act(o[actor], action, o.order), ['expired', 'overdue'].includes(status) ? 'order_expired' : 'invalid_status');
        assert.equal(await statusOf(o.order), stored);
        assert.deepEqual(await stockOf(o.listing), stock);
      }
    }
    await fails(act(farmer, action, randomUUID()), 'not_found');
  });
}

test('not even the owner can force another status change or edit an agreed order', async () => {
  const all = ['requested', 'accepted', 'declined', 'expired', 'completed', 'cancelled'];
  const allowed = { requested: ['accepted', 'declined', 'expired', 'cancelled'], accepted: ['completed'] };
  for (const from of all) {
    const { order } = await orderIn(from);
    for (const to of all.filter((s) => s !== from && !allowed[from]?.includes(s))) {
      await fails(owner('update orders set status = $1 where id = $2', [to, order]), 'invalid_status');
    }
    await fails(owner('update orders set price_per_kg = 1 where id = $1', [order]), 'forbidden');
  }
});

test('accepting reduces the stock and sells out at zero', async () => {
  const listing = await makeListing(farmer, { kg: 10 });
  const [a, b] = [await request(consumer, listing, 4), await request(other, listing, 6)];
  await act(farmer, 'accept', a);
  assert.deepEqual(await stockOf(listing), [6, 'active']);
  await act(farmer, 'accept', b);
  assert.deepEqual(await stockOf(listing), [0, 'sold_out']);
});

test('two accepts for the last 10 kg over two connections: one wins', async () => {
  const listing = await makeListing(farmer, { kg: 10 });
  const orders = [await request(consumer, listing, 10), await request(other, listing, 10)];
  const clients = orders.map(() => new pg.Client({ connectionString: urls.apiUrl }));
  await Promise.all(clients.map((client) => client.connect()));
  try {
    for (const client of clients) {
      await client.query('begin');
      await client.query("select set_config('app.user_id', $1, true)", [farmer]);
    }
    const pids = await Promise.all(clients.map(async (c) => (await c.query('select pg_backend_pid() as pid')).rows[0].pid));
    assert.notEqual(pids[0], pids[1]);
    // The first holds the listing and has not committed; the second must wait for it.
    await clients[0].query('select app.accept_order($1)', [orders[0]]);
    const second = clients[1].query('select app.accept_order($1)', [orders[1]]).then(() => 'accepted', (error) => error.message);
    const waiting = async () => (await owner('select cardinality(pg_blocking_pids($1)) as n', [pids[1]]))[0].n > 0;
    for (let i = 0; !(await waiting()); i++) {
      assert.ok(i < 200, 'the second accept did not wait');
      await new Promise((resolve) => setTimeout(resolve, 10));
    }
    await clients[0].query('commit');
    assert.equal(await second, 'insufficient_stock');
    await clients[1].query('rollback');
  } finally {
    await Promise.all(clients.map((client) => client.end()));
  }
  assert.deepEqual(await stockOf(listing), [0, 'sold_out']);
  assert.deepEqual([await statusOf(orders[0]), await statusOf(orders[1])], ['accepted', 'requested']);
});

test('free races: stock never goes below zero, and one action wins per order', async () => {
  for (let round = 0; round < 8; round++) {
    const listing = await makeListing(await freshFarmer(), { kg: 10 });
    const seller = lastFarmer;
    const orders = [await request(consumer, listing, 10), await request(other, listing, 10)];
    const accepts = await Promise.allSettled(orders.map((order) => act(seller, 'accept', order)));
    assert.equal(accepts.filter((r) => r.status === 'fulfilled').length, 1);
    assert.deepEqual(await stockOf(listing), [0, 'sold_out']);

    const { order, seller: s, buyer: b } = await orderIn('requested');
    const mixed = await Promise.allSettled([act(s, 'accept', order), act(s, 'accept', order), act(s, 'decline', order), act(b, 'cancel', order)]);
    assert.equal(mixed.filter((r) => r.status === 'fulfilled').length, 1);
  }
});

test('an overdue request counts as expired before the job runs', async () => {
  const { order, listing, seller, buyer } = await orderIn('overdue');
  assert.equal(await statusOf(order), 'requested');
  assert.equal((await get(buyer, order)).status, 'expired');
  assert.equal((await as(seller, 'select status from app.my_orders(null, null, 20)'))[0].status, 'expired');
  assert.deepEqual(await contact(buyer, order), []);
  await request(buyer, listing); // no longer blocks a new request
  assert.equal(await statusOf(order), 'expired');
});

test('the job also returns requests that a new request expired, once', async () => {
  await as(null, 'select app.expire_orders()');
  const { order, listing, buyer } = await orderIn('overdue');
  await request(buyer, listing);
  assert.equal(await statusOf(order), 'expired');
  const more = [];
  for (let i = 0; i < 10; i++) more.push((await orderIn('overdue')).order);
  const runs = await Promise.all([1, 2, 3].map(() => as(null, 'select app.expire_orders() as id')));
  assert.deepEqual(runs.flat().map((row) => row.id).sort(), [order, ...more].sort());
  assert.deepEqual(await as(null, 'select app.expire_orders() as id'), []);
});

test('two jobs at once: the second skips what the first has not committed', async () => {
  const { order } = await orderIn('overdue');
  const client = new pg.Client({ connectionString: urls.apiUrl });
  await client.connect();
  try {
    await client.query('begin');
    assert.deepEqual((await client.query('select app.expire_orders() as id')).rows, [{ id: order }]);
    assert.deepEqual(await as(null, 'select app.expire_orders() as id'), []);
    await client.query('rollback'); // the first job crashed, so the order is still to be told
    assert.deepEqual(await as(null, 'select app.expire_orders() as id'), [{ id: order }]);
  } finally {
    await client.end();
  }
});

test('the job expires overdue requests once and nothing else', async () => {
  await as(null, 'select app.expire_orders()');
  const [late, open, accepted] = [await orderIn('overdue'), await orderIn('requested'), await orderIn('accepted')];
  await makeOverdue(accepted.order);
  const expired = (await as(null, 'select app.expire_orders() as id')).map((row) => row.id);
  assert.deepEqual(expired, [late.order]);
  assert.deepEqual(await as(null, 'select app.expire_orders() as id'), []);
  assert.deepEqual([await statusOf(open.order), await statusOf(accepted.order)], ['requested', 'accepted']);
});

test('phone and position: only for the parties of an accepted order', async () => {
  for (const status of ['requested', 'declined', 'cancelled', 'expired', 'overdue', 'completed']) {
    const { order, seller, buyer } = await orderIn(status);
    assert.deepEqual([await contact(seller, order), await contact(buyer, order)], [[], []], status);
  }
  const { order, seller, buyer } = await orderIn('accepted', { lat: 27.6298, lng: 85.5214 });
  const phone = async (id) => (await owner('select phone from profiles where id = $1', [id]))[0].phone;
  assert.deepEqual(await contact(buyer, order), [{ phone: await phone(seller), lat: 27.6298, lng: 85.5214 }]);
  assert.deepEqual(await contact(seller, order), [{ phone: await phone(buyer), lat: null, lng: null }]);
  for (const user of [other, farmer, null]) assert.deepEqual(await contact(user, order), []);
});

test('order rows: both parties, no phone or position, nobody else', async () => {
  const { order, seller, buyer } = await orderIn('accepted');
  for (const [me, them] of [[seller, buyer], [buyer, seller]]) {
    const row = await get(me, order);
    assert.equal(row.counterpart_id, them);
    const [listing] = await owner('select municipality, district from listings where id = $1', [row.listing_id]);
    assert.deepEqual([row.pickup_municipality, row.pickup_district], [listing.municipality, listing.district]);
    assert.deepEqual(Object.keys(row).filter((key) => /phone|lat|lng|grid/.test(key)), []);
    assert.ok(!JSON.stringify(row).includes('+977'));
    assert.deepEqual((await as(me, 'select id from app.my_orders(null, null, 20)')), [{ id: order }]);
  }
  await fails(get(other, order), 'not_found');
  await fails(get(other, null), 'not_found');
});

test('an accepted order keeps its photo after the farmer closes the listing', async () => {
  const { order, listing, seller, buyer } = await orderIn('accepted');
  await as(seller, 'select app.close_listing($1)', [listing]);
  const { photo_key: photo, status } = await get(buyer, order);
  assert.equal(status, 'accepted');
  assert.deepEqual(await as(null, 'select app.photo_visible($1) as ok', [photo]), [{ ok: true }]);
  assert.equal((await contact(buyer, order)).length, 1);
});

test('reviews: once, by the consumer, after completion', async () => {
  const { order, seller, buyer, listing } = await orderIn('accepted');
  const review = (user, rating = 4, comment = ' Good ') => as(user, 'select app.create_review($1, $2, $3) as id', [order, rating, comment]);
  await fails(review(buyer), 'invalid_status');
  await act(seller, 'complete', order);
  await fails(review(seller), 'forbidden');
  await fails(review(other), 'not_found');
  for (const rating of [0, 6, null]) await fails(review(buyer, rating), 'validation_failed');
  await fails(review(buyer, 5, 'x'.repeat(1001)), 'validation_failed');
  const results = await Promise.allSettled([review(buyer), review(buyer)]);
  assert.deepEqual(results.map((r) => r.reason?.message).filter(Boolean), ['already_reviewed']);
  assert.equal((await get(buyer, order)).reviewed, true);
  const [row] = await as(other, 'select * from app.get_listing($1)', [listing]);
  assert.deepEqual([row.farmer_rating, row.farmer_review_count], [4, 1]);
});

test('reports: a real listing or another user', async () => {
  const listing = await makeListing(farmer);
  const report = (...args) => as(consumer, 'select app.create_report($1, $2, $3) as id', args);
  await report('listing', listing, 'fake photo');
  await report('user', farmer, 'rude');
  await fails(report('listing', farmer, 'x'), 'not_found');
  await fails(report('user', randomUUID(), 'x'), 'not_found');
  for (const args of [['order', listing, 'x'], ['user', consumer, 'x'], ['user', farmer, ' '], ['user', null, 'x']]) {
    await fails(report(...args), 'validation_failed');
  }
});

test('notifications reach the right person for the present status only', async () => {
  const { order, seller, buyer } = await orderIn('requested');
  for (const user of [seller, buyer]) {
    await registerToken(user, await makeSession(user), `token-${user}`);
  }
  const targets = async (event, user = null) =>
    (await as(user, 'select * from app.notification_targets($1, $2)', [order, event])).map((row) => row.token);
  assert.deepEqual(await targets('requested', buyer), [`token-${seller}`]);
  assert.deepEqual(await targets('requested'), [`token-${seller}`]);
  assert.deepEqual(await targets('requested', other), []);
  assert.deepEqual(await targets('accepted', seller), []);
  await act(seller, 'accept', order);
  assert.deepEqual(await targets('accepted', seller), [`token-${buyer}`]);
  assert.deepEqual(await targets('requested'), []);
  await owner("update private.sessions set expires_at = now() where account_id = $1", [buyer]);
  assert.deepEqual(await targets('accepted'), []); // no pushes to a phone whose session has run out
  await fails(targets('anything'), 'validation_failed');
});
