import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { test } from 'node:test';
import { asOwner, FARM, logged, newListing, newPerson } from '../helpers/api.js';
import type { Context } from './api.test.js';

const LISTING_FIELDS = [
  'availableUntil', 'category', 'createdAt', 'distanceKm', 'district', 'farmerId', 'farmerName', 'farmerRating',
  'farmerReviewCount', 'id', 'municipality', 'nameEn', 'nameNe', 'photoUrl', 'pricePerKg', 'produceTypeId',
  'quantityRemainingKg', 'status',
];

export function flowTests(context: Context): void {
  test('farmer and consumer: list, browse, request, accept, complete, rate', async () => {
    const { api } = context;
    const [farmer, consumer] = await Promise.all([newPerson(api, 'farmer'), newPerson(api, 'consumer')]);
    for (const [person, token] of [[farmer, 'farmer-device'], [consumer, 'consumer-device']] as const) {
      assert.equal((await person.call('PUT', '/v1/device-tokens', { token, platform: 'android' })).status, 204);
    }

    const types = await consumer.call('GET', '/v1/produce-types');
    assert.deepEqual(Object.keys(types.body.items[0]).sort(), ['category', 'iconUrl', 'id', 'nameEn', 'nameNe']);
    const listingId = await newListing(farmer);

    const search = '/v1/listings?q=tomato&category=fruiting&lat=27.7&lng=85.3&radiusKm=50&limit=50';
    const feed = await consumer.call('GET', search);
    assert.equal(feed.status, 200);
    const listing = feed.body.items.find((item: { id: string }) => item.id === listingId);
    assert.deepEqual(Object.keys(listing).sort(), LISTING_FIELDS);
    assert.equal(typeof listing.distanceKm, 'number');
    assert.equal(listing.pricePerKg, 80.5);
    assert.match(listing.createdAt, /^\d{4}-\d\d-\d\dT[\d:.]+Z$/);
    assert.match(listing.availableUntil, /^\d{4}-\d\d-\d\d$/);
    const viewed = await consumer.call('POST', '/v1/events', { type: 'view', produceTypeId: 1, district: 'Kavre' });
    assert.equal(viewed.status, 204);

    const order = { id: randomUUID(), listingId, quantityKg: 4 };
    const requested = await consumer.call('POST', '/v1/orders', order);
    assert.equal(requested.status, 201);
    const { id: orderId, status, subtotal, serviceFee, total, counterpart, pickup } = requested.body;
    assert.equal(orderId, order.id);
    // Sent again, as after a lost answer: the same order, and no second notification.
    const repeated = await consumer.call('POST', '/v1/orders', order);
    assert.deepEqual([repeated.status, repeated.body], [201, requested.body]);
    assert.deepEqual([status, subtotal, serviceFee, total], ['requested', 322, 0, 322]);
    assert.deepEqual(counterpart, { id: farmer.id, name: 'Sita Tamang', municipality: 'Banepa', district: 'Kavre' });
    assert.deepEqual(pickup, { municipality: listing.municipality, district: listing.district });
    const again = await consumer.call('POST', '/v1/orders', { id: randomUUID(), listingId, quantityKg: 1 });
    assert.deepEqual([again.status, again.body.error.code], [409, 'duplicate_request']);

    const [mine] = (await farmer.call('GET', '/v1/listings/mine')).body.items;
    assert.deepEqual([mine.pendingRequests, mine.quantityRemainingKg], [1, 10]);
    for (const person of [farmer, consumer]) {
      for (const path of ['/v1/orders', `/v1/orders/${orderId}`, `/v1/listings/${listingId}`]) {
        assert.equal((await person.call('GET', path)).status, 200);
      }
    }

    // Until here, nobody may have seen the other's number or the farm's position.
    assert.equal(farmer.sees(consumer.phone.slice(4)), false);
    assert.equal(consumer.sees(farmer.phone.slice(4)), false);
    assert.equal(consumer.sees('27.691') || consumer.sees('85.341'), false);

    const accepted = await farmer.call('POST', `/v1/orders/${orderId}/accept`);
    assert.equal(accepted.status, 200);
    assert.deepEqual(accepted.body.contact, { phone: consumer.phone, lat: null, lng: null });
    const contact = { phone: farmer.phone, ...FARM };
    assert.deepEqual((await consumer.call('GET', `/v1/orders/${orderId}`)).body.contact, contact);
    assert.deepEqual((await consumer.call('GET', '/v1/orders')).body.items[0].contact, contact);
    assert.equal((await consumer.call('GET', `/v1/listings/${listingId}`)).body.quantityRemainingKg, 6);

    const rate = () => consumer.call('POST', `/v1/orders/${orderId}/review`, { rating: 5, comment: 'राम्रो\nधन्यवाद' });
    assert.equal((await rate()).body.error.code, 'invalid_status');
    const completed = await farmer.call('POST', `/v1/orders/${orderId}/complete`);
    assert.deepEqual([completed.body.status, completed.body.contact], ['completed', null]);
    assert.equal((await rate()).status, 201);
    assert.equal((await rate()).body.error.code, 'already_reviewed');
    assert.equal((await consumer.call('GET', `/v1/orders/${orderId}`)).body.reviewed, true);
    const rated = (await consumer.call('GET', `/v1/listings/${listingId}`)).body;
    assert.deepEqual([rated.farmerRating, rated.farmerReviewCount], [5, 1]);

    await api.settled();
    const sent = api.pushes.filter((push) => push.data.orderId === orderId);
    // Sending is asynchronous: an event that is out of date by then is dropped.
    assert.ok(sent.some(({ token, data }) => token === 'farmer-device' && data.event === 'requested'));
    assert.ok(sent.some(({ token, data }) => token === 'consumer-device' && data.event === 'accepted'));
    assert.ok(sent.some(({ token, data }) => token === 'consumer-device' && data.event === 'completed'));
    assert.equal(sent.length, 3);
    assert.equal(JSON.stringify(sent).includes('+977'), false);
  });

  test('two buyers, one stock: only one of two simultaneous accepts works', async () => {
    const { api } = context;
    const [farmer, ...buyers] = await Promise.all([
      newPerson(api, 'farmer'), newPerson(api, 'consumer'), newPerson(api, 'consumer'),
    ]);
    // A push service that fails must not disturb any request below.
    await farmer.call('PUT', '/v1/device-tokens', { token: 'broken-device', platform: 'ios' });
    const listingId = await newListing(farmer);
    const orders = await Promise.all(
      buyers.map(async (buyer) => (await buyer.call('POST', '/v1/orders', { id: randomUUID(), listingId, quantityKg: 10 })).body.id),
    );
    const answers = await Promise.all(orders.map((id) => farmer.call('POST', `/v1/orders/${id}/accept`)));
    assert.deepEqual(answers.map(({ status }) => status).sort(), [200, 409]);
    assert.equal(answers.find(({ status }) => status === 409)!.body.error.code, 'insufficient_stock');
    const [listing] = (await farmer.call('GET', '/v1/listings/mine')).body.items;
    assert.deepEqual([listing.quantityRemainingKg, listing.status], [0, 'sold_out']);
  });

  test('an unanswered request expires, and the job tells the consumer once', async () => {
    const { api, db } = context;
    const [farmer, consumer] = await Promise.all([newPerson(api, 'farmer'), newPerson(api, 'consumer')]);
    await consumer.call('PUT', '/v1/device-tokens', { token: 'expiry-device', platform: 'ios' });
    const listingId = await newListing(farmer);
    const { id } = (await consumer.call('POST', '/v1/orders', { id: randomUUID(), listingId, quantityKg: 2 })).body;
    await asOwner(db, "update public.orders set expires_at = now() - interval '1 minute' where id = $1", [id]);

    const late = await farmer.call('POST', `/v1/orders/${id}/accept`);
    assert.deepEqual([late.status, late.body.error.code], [409, 'order_expired']);
    // A new request closes the overdue one before the job runs. The consumer is still told.
    const next = await consumer.call('POST', '/v1/orders', { id: randomUUID(), listingId, quantityKg: 3 });
    assert.equal(next.status, 201);
    await Promise.all([api.runExpiryJob(), api.runExpiryJob()]);
    await api.settled();
    const sent = api.pushes.filter((push) => push.token === 'expiry-device');
    assert.deepEqual(sent.map((push) => push.data), [{ orderId: id, event: 'expired' }]);
    assert.equal((await consumer.call('GET', `/v1/orders/${id}`)).body.status, 'expired');
  });

  test('hiding a listing cancels its waiting requests, and the job tells each buyer once', async () => {
    const { api, db } = context;
    const [farmer, waiting, accepted] = await Promise.all([
      newPerson(api, 'farmer'), newPerson(api, 'consumer'), newPerson(api, 'consumer'),
    ]);
    const devices = [[farmer, 'removed-farmer'], [waiting, 'removed-waiting'], [accepted, 'removed-accepted']] as const;
    for (const [person, token] of devices) {
      assert.equal((await person.call('PUT', '/v1/device-tokens', { token, platform: 'android' })).status, 204);
    }
    const listingId = await newListing(farmer);
    const request = async (buyer: typeof waiting) =>
      (await buyer.call('POST', '/v1/orders', { id: randomUUID(), listingId, quantityKg: 2 })).body.id as string;
    const [waitingId, acceptedId] = [await request(waiting), await request(accepted)];
    await farmer.call('POST', `/v1/orders/${acceptedId}/accept`);
    await api.settled();
    const before = api.pushes.length;

    await asOwner(db, "update public.listings set status = 'hidden' where id = $1", [listingId]);
    assert.equal((await waiting.call('GET', `/v1/orders/${waitingId}`)).body.status, 'cancelled');
    assert.equal((await accepted.call('GET', `/v1/orders/${acceptedId}`)).body.status, 'accepted');
    const late = await farmer.call('POST', `/v1/orders/${waitingId}/accept`);
    assert.deepEqual([late.status, late.body.error.code], [409, 'invalid_status']);

    await Promise.all([api.runExpiryJob(), api.runExpiryJob()]);
    await api.runExpiryJob();
    await api.settled();
    const sent = api.pushes.slice(before).filter(({ token }) => token.startsWith('removed-'));
    assert.deepEqual(
      sent.map(({ token, title, data }) => ({ token, title, data })),
      [{ token: 'removed-waiting', title: 'अनुरोध रद्द भयो', data: { orderId: waitingId, event: 'listing_removed' } }],
    );
  });

  test('the pickup point keeps every digit and reaches only the accepted buyer', async () => {
    const { api } = context;
    const [farmer, buyer, other] = await Promise.all([
      newPerson(api, 'farmer'), newPerson(api, 'consumer'), newPerson(api, 'consumer'),
    ]);
    const listingId = await newListing(farmer);
    const ids = await Promise.all([buyer, other].map(async (person) =>
      (await person.call('POST', '/v1/orders', { id: randomUUID(), listingId, quantityKg: 2 })).body.id));
    await farmer.call('POST', `/v1/orders/${ids[0]}/accept`);
    assert.deepEqual((await buyer.call('GET', `/v1/orders/${ids[0]}`)).body.contact, { phone: farmer.phone, ...FARM });

    const refused = await farmer.call('POST', '/v1/listings', { lat: 91.691234, lng: 185.341234 });
    assert.equal(refused.status, 400);
    for (const path of ['/v1/orders', `/v1/orders/${ids[1]}`, `/v1/listings/${listingId}`, '/v1/listings?lat=27.7&lng=85.3']) {
      assert.equal((await other.call('GET', path)).status, 200);
    }
    await farmer.call('GET', '/v1/listings/mine');
    await farmer.call('GET', '/v1/orders');
    for (const digits of ['.691234', '.341234']) {
      assert.equal(other.sees(digits) || farmer.sees(digits), false);
      assert.equal(logged.some((line) => line.includes(digits)), false);
    }
    assert.equal(logged.some((line) => line.includes(farmer.phone.slice(4))), false);
  });

  test('lists come in pages without gaps or repeats', async () => {
    const farmer = await newPerson(context.api, 'farmer');
    const ids: string[] = [];
    for (let i = 0; i < 5; i++) ids.unshift(await newListing(farmer));
    const seen: string[] = [];
    let cursor: string | null = null;
    let pages = 0;
    do {
      const next: string = cursor ? `&cursor=${cursor}` : '';
      const { body } = await farmer.call('GET', `/v1/listings/mine?limit=2${next}`);
      seen.push(...body.items.map((item: { id: string }) => item.id));
      cursor = body.nextCursor;
      pages++;
    } while (cursor && pages < 10);
    assert.deepEqual([pages, seen], [3, ids]);
  });
}
