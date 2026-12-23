import assert from 'node:assert/strict';
import { randomBytes, randomUUID } from 'node:crypto';
import { test } from 'node:test';
import { type Answer, asOwner, listingBody, newListing, newPerson, newPhotoKey, Person, startApi, type TestDatabase } from '../helpers/api.js';
import type { Context } from './api.test.js';

async function deviceCount(db: TestDatabase, token: string): Promise<number> {
  return (await asOwner(db, 'select 1 from public.device_tokens where token = $1', [token])).length;
}

async function expectError(call: Promise<Answer>, status: number, code: string): Promise<void> {
  const answer = await call;
  assert.deepEqual([answer.status, answer.body?.error?.code], [status, code]);
  assert.deepEqual(Object.keys(answer.body), ['error']);
  assert.deepEqual(Object.keys(answer.body.error), ['code', 'message']);
}

export function ruleTests(context: Context): void {
  test('each side can only do what is theirs, and strangers learn nothing', async () => {
    const { api } = context;
    const [farmer, otherFarmer, consumer, stranger] = await Promise.all([
      newPerson(api, 'farmer'), newPerson(api, 'farmer'), newPerson(api, 'consumer'), newPerson(api, 'consumer'),
    ]);
    const listingId = await newListing(farmer);
    const order = `/v1/orders/${(await consumer.call('POST', '/v1/orders', { id: randomUUID(), listingId, quantityKg: 2 })).body.id}`;

    await expectError(consumer.call('POST', `${order}/accept`), 403, 'forbidden');
    await expectError(consumer.call('POST', `${order}/decline`), 403, 'forbidden');
    await expectError(farmer.call('POST', `${order}/cancel`), 403, 'forbidden');
    for (const person of [stranger, otherFarmer]) {
      await expectError(person.call('GET', order), 404, 'not_found');
      for (const action of ['accept', 'decline', 'cancel', 'complete']) {
        await expectError(person.call('POST', `${order}/${action}`), 404, 'not_found');
      }
      assert.deepEqual((await person.call('GET', '/v1/orders')).body, { items: [], nextCursor: null });
    }
    await expectError(farmer.call('POST', '/v1/orders', { id: randomUUID(), listingId, quantityKg: 1 }), 403, 'wrong_role');
    await expectError(otherFarmer.call('POST', `/v1/listings/${listingId}/close`), 404, 'not_found');
    const listingWithPhotoOf = (person: Person) => listingBody(`${person.id}/${randomUUID()}.webp`);
    await expectError(otherFarmer.call('POST', '/v1/listings', listingWithPhotoOf(farmer)), 400, 'validation_failed');
    await expectError(consumer.call('POST', '/v1/listings', listingWithPhotoOf(consumer)), 403, 'wrong_role');

    await expectError(farmer.call('POST', `${order}/complete`), 409, 'invalid_status');
    assert.equal((await consumer.call('POST', `${order}/cancel`)).body.status, 'cancelled');
    await expectError(farmer.call('POST', `${order}/accept`), 409, 'invalid_status');
    const second = (await stranger.call('POST', '/v1/orders', { id: randomUUID(), listingId, quantityKg: 2 })).body;
    assert.equal((await farmer.call('POST', `/v1/orders/${second.id}/decline`)).body.status, 'declined');
    await expectError(consumer.call('POST', '/v1/orders', { id: randomUUID(), listingId, quantityKg: 11 }), 409, 'insufficient_stock');

    const report = { targetType: 'listing', targetId: listingId, reason: 'Fake photo' };
    assert.equal((await consumer.call('POST', '/v1/reports', report)).status, 201);
    assert.equal((await farmer.call('POST', `/v1/listings/${listingId}/close`)).status, 204);
    await expectError(consumer.call('GET', `/v1/listings/${listingId}`), 404, 'not_found');
    await expectError(consumer.call('POST', '/v1/orders', { id: randomUUID(), listingId, quantityKg: 1 }), 409, 'listing_unavailable');
  });

  test('sending a listing again returns the same one', async () => {
    const farmer = await newPerson(context.api, 'farmer');
    const body = listingBody(await newPhotoKey(farmer), { lat: null, lng: null });
    const answers = await Promise.all([1, 2, 3].map(() => farmer.call('POST', '/v1/listings', body)));
    for (const answer of answers) assert.deepEqual([answer.status, answer.body], [201, { id: body.id }]);
    assert.equal((await farmer.call('GET', '/v1/listings/mine')).body.items.length, 1);
  });

  test('a suspended person cannot write, nor can someone without a profile', async () => {
    const { api, db } = context;
    const farmer = await newPerson(api, 'farmer');
    await asOwner(db, 'update public.profiles set is_suspended = true where id = $1', [farmer.id]);
    const listing = listingBody(`${farmer.id}/${randomUUID()}.webp`);
    await expectError(farmer.upload(Buffer.from('x')), 403, 'suspended');
    await expectError(farmer.call('POST', '/v1/listings', listing), 403, 'suspended');
    await expectError(farmer.call('PATCH', '/v1/profile', { fullName: 'New' }), 403, 'suspended');

    const nobody = new Person(api);
    await nobody.signIn();
    const order = { id: randomUUID(), listingId: randomUUID(), quantityKg: 1 };
    await expectError(nobody.call('POST', '/v1/orders', order), 403, 'profile_required');
    await expectError(nobody.call('PATCH', '/v1/profile', { fullName: 'New' }), 403, 'profile_required');
    await expectError(nobody.call('PUT', '/v1/device-tokens', { token: 'x', platform: 'ios' }), 403, 'profile_required');
  });

  test('a device token moves to whoever signs in last, and can be removed', async () => {
    const { api, db } = context;
    const [first, second] = await Promise.all([newPerson(api, 'consumer'), newPerson(api, 'consumer')]);
    const token = randomUUID();
    for (const person of [first, first, second]) {
      assert.equal((await person.call('PUT', '/v1/device-tokens', { token, platform: 'android' })).status, 204);
    }
    // It belongs to the session: signing in again and ending the old session removes it.
    assert.equal(await deviceCount(db, token), 1);
    const old = second.accessToken;
    await second.signIn();
    assert.equal((await api.call('POST', '/v1/auth/logout', undefined, { token: old })).status, 204);
    assert.equal(await deviceCount(db, token), 0);
    await second.call('PUT', '/v1/device-tokens', { token, platform: 'android' });
    assert.equal((await second.call('DELETE', '/v1/device-tokens', { token })).status, 204);
    assert.equal(await deviceCount(db, token), 0);
  });

  test('bad input is refused with one error format', async () => {
    const { api } = context;
    const [farmer, consumer] = await Promise.all([newPerson(api, 'farmer'), newPerson(api, 'consumer')]);
    const key = await newPhotoKey(farmer);
    const badListings = [
      { status: 'active' }, { farmerId: farmer.id }, { quantityKg: '10' }, { quantityKg: 0 }, { quantityKg: 1.234 },
      { quantityKg: 1e-7 }, { quantityKg: 1.0000001 }, { pricePerKg: 1e-7 }, { pricePerKg: 100000.01 }, { pricePerKg: 1e21 },
      { photoKey: `${farmer.id}/${randomUUID()}.webp` }, { district: 'x'.repeat(81) },
      { pricePerKg: -1 }, { pricePerKg: 1e9 }, { photoKey: 'x' }, { photoKey: `${farmer.id}/../x.webp` },
      { availableUntil: '2026-02-31' }, { availableUntil: '2020-01-01' }, { lat: 91 }, { lat: null }, { id: '1' },
      { produceTypeId: 99999 }, { district: '  ' }, { municipality: 'a\u0000b' },
    ];
    for (const change of badListings) {
      await expectError(farmer.call('POST', '/v1/listings', listingBody(key, change)), 400, 'validation_failed');
    }
    // The app can never send a price with a request.
    const order = { id: randomUUID(), listingId: randomUUID(), quantityKg: 1, pricePerKg: 1 };
    await expectError(consumer.call('POST', '/v1/orders', order), 400, 'validation_failed');
    const { pricePerKg: _, ...plain } = order;
    for (const change of [{ quantityKg: 1e-7 }, { quantityKg: 1e-300 }, { quantityKg: 0.001 }, { id: undefined }, { id: 'x' }]) {
      await expectError(consumer.call('POST', '/v1/orders', { ...plain, ...change }), 400, 'validation_failed');
    }
    for (const length of [0, 1001, 4000]) {
      const device = { token: 'x'.repeat(length), platform: 'ios' };
      await expectError(consumer.call('PUT', '/v1/device-tokens', device), 400, 'validation_failed');
    }
    const longest = { token: randomBytes(500).toString('hex'), platform: 'ios' };
    assert.equal((await consumer.call('PUT', '/v1/device-tokens', longest)).status, 204);
    const queries = [
      'limit=51', 'limit=0', 'limit=x', 'cursor=abc', 'lat=1', 'radiusKm=5', 'category=meat', 'q=a&q=b', 'other=1', 'q=%00',
      'lat=&lng=', 'lat=27.7&lng=', 'lat=%20&lng=%20', 'lat=1e1&lng=85', 'limit=', 'cursor=', 'category=', 'q=', 'q=%20', 'lat=27&lng=85&radiusKm=',
    ];
    for (const query of queries) {
      await expectError(consumer.call('GET', `/v1/listings?${query}`), 400, 'validation_failed');
    }
    for (const phone of ['9812345678', '+9771234567890', '+97798123456789', '+9779812345678\n', null]) {
      await expectError(api.call('POST', '/v1/auth/otp', { phone, deviceId: 'device-123' }), 400, 'validation_failed');
    }
    await expectError(consumer.call('GET', '/v1/orders/not-an-id'), 400, 'validation_failed');
    await expectError(api.call('GET', '/v1/nothing'), 404, 'not_found');
    await expectError(api.call('GET', '/v1/listings'), 401, 'unauthenticated');
    await expectError(api.call('POST', '/v1/auth/otp', { phone: 'x'.repeat(40_000) }), 400, 'validation_failed');

    const broken = await fetch(`${api.url}/v1/auth/otp`, {
      method: 'POST', headers: { 'content-type': 'application/json' }, body: '{"phone":',
    });
    const { error } = (await broken.json()) as { error: { code: string } };
    assert.deepEqual([broken.status, error.code], [400, 'validation_failed']);
  });

  test('health answers with security headers', async () => {
    const { status, body, headers } = await context.api.call('GET', '/health');
    assert.deepEqual([status, body], [200, { status: 'ok' }]);
    assert.ok(headers.get('strict-transport-security'));
    assert.equal(headers.get('x-powered-by'), null);
  });

  test('closing lets running requests finish, then stops', async () => {
    const api = await startApi(context.db);
    api.delay.sms = 500;
    const { phone, deviceId } = new Person(api);
    const running = api.call('POST', '/v1/auth/otp', { phone, deviceId });
    while (!api.codeFor(phone)) await new Promise((resolve) => setTimeout(resolve, 10)); // Now it is inside.
    const [answer] = await Promise.all([running, api.stop()]);
    assert.equal(answer.status, 200);
    await assert.rejects(api.call('GET', '/health'));
  });
}
