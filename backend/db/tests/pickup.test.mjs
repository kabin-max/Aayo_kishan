import assert from 'node:assert/strict';
import { before, test } from 'node:test';
import { fails, open } from './helpers.mjs';

const { owner, as, makeUser, makeListing, request, act } = open(import.meta.url);
const POINT = { lat: 27.7123456, lng: 85.3387654 };
let farmer, buyer, stranger, listing, order;

before(async () => {
  [farmer, buyer, stranger] = [await makeUser('farmer'), await makeUser('consumer'), await makeUser('consumer')];
  listing = await makeListing(farmer, POINT);
  order = await request(buyer, listing);
});

/** Fails if any value in the rows comes near the point, whatever its column is called. */
function assertNoPoint(rows, where) {
  assert.ok(rows.length > 0, `${where}: no rows`);
  for (const [key, value] of rows.flatMap((row) => Object.entries(row))) {
    assert.ok(!/lat|lng|grid|coord/.test(key), `${where}: ${key}`);
    if (value === null || value instanceof Date) continue;
    assert.ok(!/27\.7|85\.3/.test(String(value)), `${where}: ${key} = ${value}`);
  }
}

async function readEverything() {
  const near = [POINT.lat, POINT.lng];
  for (const user of [farmer, buyer, stranger]) {
    if ((await owner('select status from listings where id = $1', [listing]))[0].status === 'active') {
      assertNoPoint(await as(user, 'select * from app.browse_listings(null, null, $1, $2, 50, null, null, 50)', near), 'feed');
      assertNoPoint(await as(user, 'select * from app.browse_listings(null, null, null, null, null, null, null, 50)'), 'feed');
    }
    assertNoPoint(await as(user, 'select * from app.get_listing($1)', [listing]), 'get_listing');
  }
  for (const user of [farmer, buyer]) {
    assertNoPoint(await as(user, 'select * from app.my_orders(null, null, 50)'), 'my_orders');
    assertNoPoint(await as(user, 'select * from app.get_order($1)', [order]), 'get_order');
  }
  assertNoPoint(await as(farmer, 'select * from app.my_listings(null, null, 50)'), 'my_listings');
  await fails(as(stranger, 'select * from app.get_order($1)', [order]), 'not_found');
}
const contact = (user) => as(user, 'select lat, lng from app.get_order_contact($1)', [order]);

test('the exact pickup point reaches only the accepted buyer', async () => {
  await readEverything();
  for (const user of [farmer, buyer, stranger]) assert.deepEqual(await contact(user), []);

  await act(farmer, 'accept', order);
  await readEverything();
  assert.deepEqual(await contact(buyer), [POINT]); // to the last decimal
  assert.deepEqual(await contact(farmer), [{ lat: null, lng: null }]);
  assert.deepEqual(await contact(stranger), []);

  await act(farmer, 'complete', order);
  await readEverything();
  for (const user of [farmer, buyer, stranger]) assert.deepEqual(await contact(user), []);
});

test('distances cannot tell two pickup points in one grid cell apart', async () => {
  const moved = await makeListing(farmer, { lat: POINT.lat - 0.02, lng: POINT.lng + 0.03 });
  for (let i = 0; i < 40; i++) {
    const spot = [27.6 + (i % 8) * 0.031, 85.2 + Math.floor(i / 8) * 0.057];
    for (const radius of [null, 5, 9, 14]) {
      const rows = await as(stranger, 'select id, distance_km from app.browse_listings(null, null, $1, $2, $3, null, null, 50)', [...spot, radius]);
      const of = (id) => rows.find((row) => row.id === id)?.distance_km;
      assert.equal(of(listing), of(moved));
    }
  }
});
