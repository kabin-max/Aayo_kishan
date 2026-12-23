import assert from 'node:assert/strict';
import { randomBytes, randomUUID } from 'node:crypto';
import { test } from 'node:test';
import { countPassed, newIp, newPerson, newPhone, Person } from '../helpers/api.js';
import type { Context } from './api.test.js';

export function limitTests(context: Context): void {
  test('junk sign-ins from a shared mobile address do not block the other phones on it', async () => {
    const { api } = context;
    const ip = newIp();
    const person = await newPerson(api, 'consumer');
    const refresh = (refreshToken: string) => api.call('POST', '/v1/auth/refresh', { refreshToken }, { ip });
    const verify = (challengeId: string) =>
      api.call('POST', '/v1/auth/verify', { challengeId, deviceId: 'device-123', code: '000000' }, { ip });

    const [tokens, challenges] = await Promise.all([
      countPassed(200, () => refresh(randomBytes(32).toString('base64url'))),
      countPassed(200, () => verify(randomUUID())),
    ]);
    assert.deepEqual([tokens, challenges], [200, 200]);
    assert.equal((await refresh(person.refreshToken)).status, 200);
    const { deviceId, phone } = new Person(api);
    const asked = await api.call('POST', '/v1/auth/otp', { phone, deviceId }, { ip });
    const login = { challengeId: asked.body.challengeId, deviceId, code: api.codeFor(phone) };
    assert.equal((await api.call('POST', '/v1/auth/verify', login, { ip })).status, 200);
  });

  test('one refresh token or one challenge can only be tried ten times a minute, from any address', async () => {
    const { api } = context;
    const refreshToken = randomBytes(32).toString('base64url');
    const login = { challengeId: randomUUID(), deviceId: 'device-123', code: '000000' };
    assert.deepEqual(
      await Promise.all([
        countPassed(15, () => api.call('POST', '/v1/auth/refresh', { refreshToken })),
        countPassed(15, () => api.call('POST', '/v1/auth/verify', login)),
      ]),
      [10, 10],
    );
  });

  test('one address can still not try without end', async () => {
    const ip = newIp();
    const { api } = context;
    const passed = await countPassed(1020, () =>
      api.call('POST', '/v1/auth/refresh', { refreshToken: randomBytes(32).toString('base64url') }, { ip }),
    );
    assert.equal(passed, 1000);
  });

  test('codes per address, and reports, events and device tokens per user, are limited', async () => {
    const { api } = context;
    const ip = newIp();
    const consumer = await newPerson(api, 'consumer');
    const report = { targetType: 'user', targetId: randomUUID(), reason: 'x' };
    const [codes, reports, events, devices] = await Promise.all([
      countPassed(305, () => api.call('POST', '/v1/auth/otp', { phone: newPhone(), deviceId: randomUUID() }, { ip })),
      countPassed(25, () => consumer.call('POST', '/v1/reports', report)),
      countPassed(125, () => consumer.call('POST', '/v1/events', { type: 'search' })),
      countPassed(35, () => consumer.call('PUT', '/v1/device-tokens', { token: randomUUID(), platform: 'ios' })),
    ]);
    assert.deepEqual({ codes, reports, events, devices }, { codes: 300, reports: 20, events: 120, devices: 30 });
  });

  test('one user cannot flood the server, also from many addresses, and others are not affected', async () => {
    const { api } = context;
    const [flooder, other] = await Promise.all([newPerson(api, 'consumer'), newPerson(api, 'consumer')]);
    // One of the 300 was used to create the profile.
    assert.equal(await countPassed(400, () => flooder.call('GET', '/v1/listings')), 299);
    const answer = await flooder.call('GET', '/v1/profile');
    assert.deepEqual([answer.status, answer.body.error.code], [429, 'rate_limited']);
    assert.equal((await other.call('GET', '/v1/profile')).status, 200);

    // The reviewer's case: whoever floods with a stolen token cannot stop the owner from signing out.
    // Both on the flooded session itself and on a new one.
    assert.equal((await flooder.call('POST', '/v1/auth/logout')).status, 204);

    // A new session does not start a new count.
    await flooder.signIn();
    assert.equal((await flooder.call('GET', '/v1/profile')).status, 429);
    assert.equal((await flooder.call('POST', '/v1/auth/logout-all')).status, 204);
  });

  test('a stolen session that floods, sign-out included, cannot keep the owner from ending it', async () => {
    const { api } = context;
    const owner = await newPerson(api, 'consumer');
    const stolen = owner.accessToken;
    await owner.signIn();
    const flood = (path: string, method = 'GET') => api.call(method, path, undefined, { token: stolen });
    assert.equal(await countPassed(320, () => flood('/v1/orders')), 299);
    assert.equal((await owner.call('POST', '/v1/auth/logout-all')).status, 204);
    assert.equal((await flood('/v1/auth/logout', 'POST')).status, 401);
    // Signing out is limited too, per session.
    assert.equal(await countPassed(30, () => flood('/v1/auth/logout', 'POST')), 19);
  });
}
