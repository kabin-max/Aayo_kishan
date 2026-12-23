import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { before, test } from 'node:test';
import { fails, open } from './helpers.mjs';

const { owner, as, makeUser, createListing, listingArgs, makeListing, suspend, request, act } = open(import.meta.url);
let farmer, consumer;
const browse = (o = {}) => as(consumer, 'select * from app.browse_listings($1, $2, $3, $4, $5, $6, $7, $8)',
  [o.q, o.category, o.lat, o.lng, o.radius, o.before, o.beforeId, o.limit ?? 50]);
const ids = (rows) => rows.map((row) => row.id);

before(async () => {
  [farmer, consumer] = [await makeUser('farmer', { name: 'Gita' }), await makeUser('consumer')];
});

test('create_listing gives the same listing to a retry', async () => {
  const id = randomUUID();
  const both = await Promise.all([makeListing(farmer, { id }), makeListing(farmer, { id })]);
  assert.deepEqual(both, [id, id]);
  await request(consumer, id, 4);
  assert.equal(await makeListing(farmer, { id, kg: 500 }), id);
  assert.deepEqual(await owner('select quantity_kg::int as kg from listings where id = $1', [id]), [{ kg: 10 }]);
  await fails(makeListing(await makeUser('farmer'), { id }), 'forbidden');
});

test('a late retry works even after the last sale day', async () => {
  const id = await makeListing(farmer);
  assert.equal(await makeListing(farmer, { id, until: '2020-01-01' }), id);
});

test('create_listing refuses bad input and consumers', async () => {
  const bad = [{ kg: 0 }, { kg: -1 }, { kg: 'NaN' }, { kg: 'Infinity' }, { kg: 1.005 }, { kg: 100001 }, { price: 0 },
    { price: 'NaN' }, { price: 0.001 }, { type: 999 }, { type: null }, { until: '2020-01-01' }, { until: '2999-01-01' },
    { lat: null }, { lng: null }, { lat: 91 }, { lng: 'NaN' }, { district: ' ' }, { municipality: 'x'.repeat(81) },
    { photo: `${consumer}/photo.webp` }, { photo: `${farmer}/../${consumer}/a.webp` }, { photo: `${farmer}/` },
    { photo: `${farmer}/a\n.webp` }, { photo: `x${farmer}/a.webp` }];
  for (const options of bad) {
    const args = listingArgs(farmer, options);
    if (options.type === null) args[1] = null;
    await assert.rejects(as(farmer, createListing, args), { message: 'validation_failed' }, JSON.stringify(options));
  }
  await fails(as(consumer, createListing, listingArgs(consumer)), 'wrong_role');
});

test('20 listings a day, also in parallel, and retries still work', async () => {
  const busy = await makeUser('farmer');
  const first = await makeListing(busy);
  await Promise.all(Array.from({ length: 17 }, () => makeListing(busy)));
  const last = await Promise.allSettled(Array.from({ length: 5 }, () => makeListing(busy)));
  assert.equal(last.filter((r) => r.status === 'fulfilled').length, 2);
  assert.ok(last.filter((r) => r.status === 'rejected').every((r) => r.reason.message === 'rate_limited'));
  assert.equal(await makeListing(busy, { id: first }), first);
  await owner("update listings set created_at = now() - interval '25 hours' where id = $1", [first]);
  await makeListing(busy);
  await owner("update listings set status = 'hidden' where farmer_id = $1", [busy]);
});

test('the feed shows no phone and no position', async () => {
  const id = await makeListing(farmer);
  const [row] = (await browse({ lat: 27.7, lng: 85.3 })).filter((r) => r.id === id);
  assert.deepEqual(Object.keys(row).sort(), ['available_until', 'category', 'created_at', 'distance_km', 'district',
    'farmer_id', 'farmer_name', 'farmer_rating', 'farmer_review_count', 'id', 'municipality', 'name_en', 'name_ne',
    'photo_key', 'price_per_kg', 'produce_type_id', 'quantity_remaining_kg', 'status']);
  assert.deepEqual([row.farmer_name, row.name_en, row.farmer_rating, row.farmer_review_count], ['Gita', 'Tomato', null, 0]);
  const [one] = await as(consumer, 'select * from app.get_listing($1)', [id]);
  assert.deepEqual({ ...one, distance_km: null }, { ...row, distance_km: null });
  const text = JSON.stringify([row, one]);
  const [{ phone }] = await owner('select phone from profiles where id = $1', [farmer]);
  assert.ok(!text.includes(phone) && !text.includes('27.62') && !text.includes('85.52'));
});

test('the feed hides sold out, closed and past listings', async () => {
  const [soldOut, closed, past] = [await makeListing(farmer), await makeListing(farmer), await makeListing(farmer)];
  await act(farmer, 'accept', await request(consumer, soldOut, 10));
  await as(farmer, 'select app.close_listing($1)', [closed]);
  await owner("update listings set available_until = private.today() - 1 where id = $1", [past]);
  const feed = ids(await browse());
  for (const id of [soldOut, closed, past]) assert.ok(!feed.includes(id));
  for (const id of [soldOut, closed, past]) await fails(request(await makeUser('consumer'), id), 'listing_unavailable');
  await fails(as(consumer, 'select * from app.get_listing($1)', [closed]), 'not_found');
  assert.equal((await as(farmer, 'select * from app.get_listing($1)', [closed]))[0].status, 'closed');
  await owner("update listings set status = 'hidden' where id = $1", [closed]);
  await fails(as(consumer, 'select * from app.get_listing($1)', [closed]), 'not_found');
});

test('only the owner closes a listing, and that cannot be undone', async () => {
  const id = await makeListing(farmer);
  const order = await request(consumer, id, 10);
  await fails(as(await makeUser('farmer'), 'select app.close_listing($1)', [id]), 'not_found');
  await fails(as(consumer, 'select app.close_listing($1)', [id]), 'wrong_role');
  await as(farmer, 'select app.close_listing($1)', [id]);
  await act(farmer, 'accept', order);
  assert.equal(await makeListing(farmer, { id }), id);
  assert.deepEqual(await owner('select status from listings where id = $1', [id]), [{ status: 'closed' }]);
  // Closing does not lift what the Kisan team did.
  await owner("update listings set status = 'hidden' where id = $1", [id]);
  await as(farmer, 'select app.close_listing($1)', [id]);
  assert.deepEqual(await owner('select status from listings where id = $1', [id]), [{ status: 'hidden' }]);
});

test('search and category, with wildcards taken literally', async () => {
  const [potato, spinach] = [await makeListing(farmer, { type: 2 }), await makeListing(farmer, { type: 7 })];
  assert.deepEqual(ids(await browse({ q: 'POTA' })), [potato]);
  assert.deepEqual(ids(await browse({ q: ' आलु ' })), [potato]);
  assert.deepEqual(ids(await browse({ category: 'leafy' })), [spinach]);
  for (const q of ['%', '_', '\\', "' or 1=1 --"]) assert.deepEqual(await browse({ q }), []);
  assert.ok((await browse({ q: '  ' })).length >= 2);
  for (const o of [{ category: 'meat' }, { q: 'x'.repeat(101) }, { radius: 10 }, { lat: 27, lng: 85, radius: 0 },
    { lat: 27 }, { lat: 'NaN', lng: 85 }]) await fails(browse(o), 'validation_failed');
});

test('distance and radius use the snapped position only', async () => {
  // Two farms in one grid cell, kilometres apart, and one without a position.
  const near = await makeListing(farmer, { type: 24, lat: 27.6298, lng: 85.5214 });
  const corner = await makeListing(farmer, { type: 24, lat: 27.6701, lng: 85.4801 });
  const none = await makeListing(farmer, { type: 24, lat: null, lng: null });
  assert.deepEqual(await owner(`select distinct round(grid_lat::numeric, 2)::text as lat, round(grid_lng::numeric, 2)::text as lng
    from listings where id = any($1)`, [[near, corner]]), [{ lat: '27.65', lng: '85.50' }]);

  for (let i = 0; i < 12; i++) {
    const rows = await browse({ q: 'mushroom', lat: 27.55 + i * 0.017, lng: 85.41 + i * 0.013 });
    const km = Object.fromEntries(rows.map((row) => [row.id, row.distance_km]));
    assert.equal(km[near], km[corner]);
    assert.equal(km[none], null);
  }
  // Standing on the farm shows the distance to the grid point; standing there shows zero.
  const at = async (lat, lng, radius) => (await browse({ q: 'mushroom', lat, lng, radius })).filter((r) => r.id === near);
  assert.ok((await at(27.6298, 85.5214))[0].distance_km > 2);
  assert.equal((await at(27.65, 85.5))[0].distance_km, 0);
  assert.equal((await at(27.6298, 85.5214, 1)).length, 0);
  assert.equal((await at(27.65, 85.5, 1)).length, 1);
  for (let radius = 1; radius <= 12; radius++) {
    const found = ids(await browse({ q: 'mushroom', lat: 27.6, lng: 85.44, radius }));
    assert.equal(found.includes(near), found.includes(corner));
    assert.ok(!found.includes(none));
  }
});

test('pages follow each other without gaps, also for equal times', async () => {
  const seller = await makeUser('farmer');
  const made = [];
  for (let i = 0; i < 7; i++) made.push(await makeListing(seller, { type: 21 }));
  await owner("update listings set created_at = '2026-01-01T00:00:00.123Z' where id = any($1)", [made.slice(0, 4)]);
  const page = async (call) => {
    const seen = [];
    for (let before = null, beforeId = null; ;) {
      const rows = await call(before, beforeId);
      if (!rows.length) return seen;
      seen.push(...ids(rows));
      ({ created_at: before, id: beforeId } = rows.at(-1)); // a JavaScript Date, as in the API
    }
  };
  const feed = await page((before, beforeId) => browse({ q: 'garlic', before, beforeId, limit: 2 }));
  const mine = await page((before, beforeId) => as(seller, 'select * from app.my_listings($1, $2, 2)', [before, beforeId]));
  for (const seen of [feed, mine]) assert.deepEqual([...seen].sort(), [...made].sort());
  assert.equal(feed.length, 7);
});

test('my_listings: own ones only, with open requests counted', async () => {
  const seller = await makeUser('farmer');
  const id = await makeListing(seller);
  await request(consumer, id, 1);
  const late = await request(await makeUser('consumer'), id, 1);
  await owner("update orders set expires_at = now() - interval '1 second' where id = $1", [late]);
  const rows = await as(seller, 'select * from app.my_listings(null, null, 20)');
  assert.deepEqual(rows.map((r) => [r.id, r.pending_requests]), [[id, 1]]);
  assert.deepEqual(await as(consumer, 'select * from app.my_listings(null, null, 20)'), []);
});

test('photo_visible: closing keeps the photo, hiding or suspension takes it down', async () => {
  const seller = await makeUser('farmer');
  const photo = `${seller}/shared.webp`;
  const visible = async (key = photo, user = null) => (await as(user, 'select app.photo_visible($1) as ok', [key]))[0].ok;
  assert.equal(await visible(), true); // uploaded, not used yet
  assert.equal(await visible(null), false);
  const [one, two] = [await makeListing(seller, { photo }), await makeListing(seller, { photo })];
  await as(seller, 'select app.close_listing($1)', [one]);
  assert.equal(await visible(), true);
  await owner("update listings set status = 'hidden' where id = $1", [one]);
  assert.equal(await visible(), false); // although the other listing is active
  assert.equal(await visible(photo, consumer), false);
  await owner("update listings set status = 'closed' where id = $1", [one]);
  assert.equal(await visible(), true);
  await suspend(seller);
  assert.equal(await visible(), false);
  assert.ok(two);
});

test('attack: the photo of a hidden listing in a new listing', async () => {
  const seller = await makeUser('farmer');
  const photo = `${seller}/bad.webp`;
  const id = await makeListing(seller, { photo });
  await owner("update listings set status = 'hidden' where id = $1", [id]);
  await fails(makeListing(seller, { photo }), 'validation_failed');
  await as(seller, 'select app.close_listing($1)', [id]);
  await fails(makeListing(seller, { photo }), 'validation_failed');
  assert.equal(await makeListing(seller, { id, photo }), id); // a retry changes nothing
  assert.deepEqual(await owner('select status from listings where farmer_id = $1', [seller]), [{ status: 'hidden' }]);
  await makeListing(seller, { photo: `${seller}/good.webp` });
});

test('events: search and view only', async () => {
  await as(consumer, "select app.log_event('search', 2, 'Kavre')");
  await as(consumer, "select app.log_event('view', null, null)");
  for (const args of [['request', 1], ['buy', 1], [null, 1], ['view', 999]]) {
    await fails(as(consumer, 'select app.log_event($1, $2, null)', args), 'validation_failed');
  }
});
