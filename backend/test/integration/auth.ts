import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { test } from 'node:test';
import { type JWTPayload, SignJWT, UnsecuredJWT } from 'jose';
import { newPerson, newPhone, Person, startApi } from '../helpers/api.js';
import type { Context } from './api.test.js';

export function authTests(context: Context): void {
  test('login: code by SMS, a session without a profile, then with one', async () => {
    const person = new Person(context.api);
    const session = await person.signIn();
    assert.equal(session.status, 200);
    assert.equal(session.body.expiresIn, 900);
    assert.equal(session.body.profile, null);
    const missing = await person.call('GET', '/v1/profile');
    assert.deepEqual([missing.status, missing.body.error.code], [403, 'profile_required']);

    const profile = { role: 'consumer', fullName: ' Ram ', district: 'Kavre', municipality: 'Banepa', language: 'en' };
    const created = await person.call('POST', '/v1/profile', profile);
    assert.equal(created.status, 201);
    assert.deepEqual(created.body, { ...profile, id: created.body.id, fullName: 'Ram', phone: person.phone });
    assert.equal((await person.call('POST', '/v1/profile', profile)).body.error.code, 'profile_exists');
    assert.equal((await person.call('PATCH', '/v1/profile', { fullName: 'Hari' })).body.fullName, 'Hari');
    assert.equal((await person.call('PATCH', '/v1/profile', { role: 'farmer' })).status, 400);
    assert.equal((await person.call('PATCH', '/v1/profile', {})).status, 400);
    assert.equal((await person.signIn()).body.profile.fullName, 'Hari');
  });

  /** Asks for a code. Returns the challenge, the code and a way to enter one. */
  const askCode = async (phone = newPhone(), deviceId: string = randomUUID()) => {
    const { body } = await context.api.call('POST', '/v1/auth/otp', { phone, deviceId });
    const verify = (code: string, change = {}) =>
      context.api.call('POST', '/v1/auth/verify', { challengeId: body.challengeId, deviceId, code, ...change });
    return { code: context.api.codeFor(phone), verify };
  };
  const otherThan = (code: string) => (code === '000000' ? '000001' : '000000');

  test('a code works once, only on its device, and three wrong tries end it', async () => {
    const first = await askCode();
    assert.equal((await first.verify(first.code, { deviceId: randomUUID() })).body.error.code, 'invalid_code');
    assert.equal((await first.verify(first.code)).status, 200);
    assert.equal((await first.verify(first.code)).body.error.code, 'invalid_code');

    const second = await askCode();
    for (let i = 0; i < 3; i++) assert.equal((await second.verify(otherThan(second.code))).status, 401);
    assert.equal((await second.verify(second.code)).body.error.code, 'invalid_code');
    const unknown = await second.verify(second.code, { challengeId: randomUUID() });
    assert.deepEqual([unknown.status, unknown.body.error.code], [401, 'invalid_code']);
  });

  test('a stranger asking for codes and guessing cannot spoil the code of the owner', async () => {
    const phone = newPhone();
    const owner = await askCode(phone);
    const stranger = await askCode(phone);
    for (let i = 0; i < 4; i++) await stranger.verify(otherThan(stranger.code));
    assert.equal((await owner.verify(owner.code)).status, 200);
  });

  test('a known phone can still sign in when strangers used up its codes; a wrong device token gives no hint', async () => {
    const { api } = context;
    const person = new Person(api);
    await person.signIn();
    const oldToken = person.deviceToken;
    await person.signIn();
    assert.notEqual(person.deviceToken, oldToken);

    const ask = (deviceToken?: string) =>
      api.call('POST', '/v1/auth/otp', { phone: person.phone, deviceId: randomUUID(), deviceToken });
    const invalid = await ask('not-a-token');
    assert.deepEqual([invalid.status, Object.keys(invalid.body)], [200, ['challengeId']]);
    // Four more: the first sign-in and the invalid token above used the shared limit too.
    for (let i = 0; i < 3; i++) assert.equal((await ask()).status, 200);

    const without = await ask();
    assert.deepEqual([without.status, without.body.error.code], [429, 'otp_rate_limited']);
    for (const token of ['not-a-token', oldToken, '']) {
      const refused = await ask(token);
      assert.deepEqual([refused.status, refused.text], [without.status, without.text]);
    }
    const known = await ask(person.deviceToken);
    assert.deepEqual([known.status, Object.keys(known.body)], [200, ['challengeId']]);
    assert.equal((await person.signIn()).status, 200);
  });

  const refresh = (refreshToken: string, ip?: string) =>
    context.api.call('POST', '/v1/auth/refresh', { refreshToken }, { ip });

  test('refresh gives new tokens; when the answer is lost, the old one works once more', async () => {
    const person = await newPerson(context.api, 'consumer');
    const lost = await refresh(person.refreshToken);
    assert.deepEqual([lost.status, lost.body.profile.id, lost.body.deviceToken], [200, person.id, undefined]);
    const recovered = await refresh(person.refreshToken);
    assert.equal(recovered.status, 200);
    assert.equal(new Set([person.refreshToken, lost.body.refreshToken, recovered.body.refreshToken]).size, 3);
    assert.equal((await refresh(recovered.body.refreshToken)).status, 200);
  });

  test('once the new access token was used, the old refresh token was not lost: reuse ends the session', async () => {
    const { api } = context;
    const person = await newPerson(api, 'consumer');
    const second = await refresh(person.refreshToken);
    const profile = () => api.call('GET', '/v1/profile', undefined, { token: second.body.accessToken });
    // The access token from before the refresh proves nothing about the new one.
    assert.equal((await person.call('GET', '/v1/profile')).status, 200);
    const recovered = await refresh(person.refreshToken);
    assert.equal(recovered.status, 200);

    person.accessToken = recovered.body.accessToken;
    assert.equal((await person.call('GET', '/v1/profile')).status, 200);
    assert.equal((await refresh(person.refreshToken)).body.error.code, 'invalid_refresh_token');
    assert.equal((await person.call('GET', '/v1/profile')).status, 401);
    assert.equal((await profile()).status, 401);
  });

  test('any other reuse of a refresh token ends the session', async () => {
    const { api } = context;
    const person = await newPerson(api, 'consumer');
    const second = await refresh(person.refreshToken);
    const third = await refresh(second.body.refreshToken);
    const reuse = await refresh(person.refreshToken);
    assert.deepEqual([reuse.status, reuse.body.error.code], [401, 'invalid_refresh_token']);
    assert.equal((await refresh(third.body.refreshToken)).status, 401);
    const access = await api.call('GET', '/v1/profile', undefined, { token: third.body.accessToken });
    assert.equal(access.body.error.code, 'unauthenticated');
  });

  test('logout ends one session at once; logout-all ends them all', async () => {
    const { api } = context;
    const person = await newPerson(api, 'consumer');
    const profileWith = async (token: string) => (await api.call('GET', '/v1/profile', undefined, { token })).status;
    const oldPhone = person.accessToken;
    await person.signIn();
    const newerPhone = person.accessToken;
    assert.equal((await api.call('POST', '/v1/auth/logout', undefined, { token: oldPhone })).status, 204);
    assert.deepEqual([await profileWith(oldPhone), await profileWith(newerPhone)], [401, 200]);

    await person.signIn();
    assert.equal((await person.call('POST', '/v1/auth/logout-all')).status, 204);
    assert.deepEqual([await profileWith(newerPhone), await profileWith(person.accessToken)], [401, 401]);
    const refresh = await api.call('POST', '/v1/auth/refresh', { refreshToken: person.refreshToken });
    assert.equal(refresh.status, 401);
  });

  test('missing, forged, unsigned and expired tokens are refused', async () => {
    const { api } = context;
    const person = await newPerson(api, 'consumer');
    const { sid, gen } = JSON.parse(Buffer.from(person.accessToken.split('.')[1]!, 'base64url').toString());
    const signed = (seconds: number, secret = api.config.accessTokenSecret, claims: JWTPayload = { sid, gen }) =>
      new SignJWT(claims)
        .setProtectedHeader({ alg: 'HS256' })
        .setSubject(person.id)
        .setIssuer('kisan-api')
        .setAudience('kisan-app')
        .setExpirationTime(new Date(Date.now() + seconds * 1000))
        .sign(new TextEncoder().encode(secret));
    const unsigned = new UnsecuredJWT({ sid, gen })
      .setSubject(person.id).setIssuer('kisan-api').setAudience('kisan-app').setExpirationTime('1h').encode();

    assert.equal((await api.call('GET', '/v1/profile', undefined, { token: await signed(60) })).status, 200);
    for (const token of [undefined, 'nonsense', await signed(60, 'x'.repeat(40)), await signed(-60), await signed(60, undefined, { sid }), unsigned]) {
      const answer = await api.call('GET', '/v1/profile', undefined, { token });
      assert.deepEqual([answer.status, answer.body.error.code], [401, 'unauthenticated']);
    }
  });

  test('the test code works when switched on', async () => {
    const api = await startApi(context.db, { OTP_TEST_CODE: '246810' });
    try {
      const login = { phone: newPhone(), deviceId: randomUUID() };
      const { challengeId } = (await api.call('POST', '/v1/auth/otp', login)).body;
      const verified = await api.call('POST', '/v1/auth/verify', { challengeId, deviceId: login.deviceId, code: '246810' });
      assert.equal(verified.status, 200);
    } finally {
      await api.stop();
    }
  });

  test('the server refuses to run as the owner of the database', async () => {
    await assert.rejects(startApi({ ...context.db, apiUrl: context.db.ownerUrl }), /limited role/);
  });
}
