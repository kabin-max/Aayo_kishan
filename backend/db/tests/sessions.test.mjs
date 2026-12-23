import assert from 'node:assert/strict';
import { test } from 'node:test';
import { fails } from './helpers.mjs';
import { openLogin } from './login.mjs';

const { api, owner, as, newPhone, registerToken, rotate, active, ageRequests, signIn } =
  openLogin(import.meta.url);

test('refresh tokens rotate, and reuse after the replacement was used ends the session for good', async () => {
  const { account, id } = await signIn('a1');
  assert.deepEqual(await rotate('a1', 'a2'), [{ session_id: id, account_id: account, generation: 2 }]);
  assert.deepEqual(await rotate('a2', 'a3'), [{ session_id: id, account_id: account, generation: 3 }]);
  assert.equal(await active(id), true);
  assert.deepEqual(await rotate('a1', 'stolen'), []);
  assert.equal(await active(id), false);
  assert.deepEqual(await rotate('a3', 'a4'), []);
  assert.deepEqual(await rotate('unknown', 'x'), []);
});

test('a lost answer: the old token works again and its unused replacement dies', async () => {
  const { account, id } = await signIn('l1');
  await rotate('l1', 'l2');
  assert.deepEqual(await rotate('l1', 'l3'), [{ session_id: id, account_id: account, generation: 3 }]);
  assert.equal((await rotate('l1', 'l4')).length, 1); // that answer was lost too
  assert.equal((await rotate('l4', 'l5')).length, 1);
  assert.deepEqual(await rotate('l1', 'l6'), []); // the replacement has been used now
  assert.equal(await active(id), false);
});

test('a revoked replacement ends the session when it turns up', async () => {
  const { id } = await signIn('r1');
  await rotate('r1', 'r2');
  await rotate('r1', 'r3');
  assert.deepEqual(await rotate('r2', 'r4'), []);
  assert.equal(await active(id), false);
  assert.deepEqual(await rotate('r3', 'r5'), []);
});

const ageExchange = (id, interval) =>
  owner('update private.sessions set replaced_at = replaced_at - $2::interval where id = $1', [id, interval]);

test('recovery ends 24 hours after the first exchange, and repeating it does not extend that', async () => {
  const { id } = await signIn('h1');
  await rotate('h1', 'h2');
  await ageExchange(id, '23 hours');
  assert.equal((await rotate('h1', 'h3')).length, 1);
  await ageExchange(id, '23 hours');
  assert.deepEqual(await rotate('h1', 'h4'), []);
  assert.equal(await active(id, 3), false);
});

test('each new exchange starts its own 24 hours', async () => {
  const { id } = await signIn('n1');
  await rotate('n1', 'n2');
  await ageExchange(id, '30 hours');
  await rotate('n2', 'n3');
  assert.equal((await rotate('n2', 'n4')).length, 1);
});

test('attack: a thief uses the old refresh token after the app used its new access token', async () => {
  const { id } = await signIn('t1');
  await rotate('t1', 't2');
  assert.equal(await active(id, 2), true); // the app made one request, so it has the answer
  assert.deepEqual(await rotate('t1', 'thief'), []);
  assert.equal(await active(id, 2), false);
  assert.deepEqual(await rotate('t2', 't3'), []);
});

test('an access token of an older generation stays valid but proves nothing', async () => {
  const { id } = await signIn('g1');
  await rotate('g1', 'g2');
  assert.equal(await active(id, 1), true);
  assert.equal((await rotate('g1', 'g3')).length, 1); // so a lost answer can still be recovered
  assert.equal(await active(id, 2), true); // the revoked replacement's access token
  assert.equal((await rotate('g1', 'g4')).length, 1);
  assert.equal(await active(id, 4), true);
  for (const generation of [0, 5, null]) assert.equal(await active(id, generation), false);
  assert.deepEqual(await rotate('g1', 'g5'), []);
});

test('session_active writes only the first time it sees a generation', async () => {
  const { id } = await signIn('w1');
  const version = async () => (await owner('select xmin::text, ctid::text from private.sessions where id = $1', [id]))[0];
  const created = await version();
  await active(id, 1);
  assert.deepEqual(await version(), created);
  await rotate('w1', 'w2');
  const rotated = await version();
  await active(id, 1);
  assert.deepEqual(await version(), rotated);
  await active(id, 2);
  const seen = await version();
  assert.notDeepEqual(seen, rotated);
  await active(id, 2);
  assert.deepEqual(await version(), seen);
});

test('the first request and the old refresh token at once: never both succeed quietly', async () => {
  for (let i = 0; i < 10; i++) {
    const { id } = await signIn(`x${i}`);
    await rotate(`x${i}`, `x${i}a`);
    const [, recovered] = await Promise.all([active(id, 2), rotate(`x${i}`, `x${i}b`)]);
    // Either the reuse ended the session, or recovery came first and the app's token is dead.
    if (recovered.length) assert.deepEqual(await rotate(`x${i}a`, `x${i}c`), []);
    assert.equal(await active(id, 3), false);
  }
});

test('two refreshes at once leave exactly one working token', async () => {
  for (let i = 0; i < 10; i++) {
    const { id } = await signIn(`p${i}`);
    const results = await Promise.all([rotate(`p${i}`, `p${i}a`), rotate(`p${i}`, `p${i}b`)]);
    assert.equal(results.flat().length, 2);
    const live = await owner('select refresh_hash from private.sessions where id = $1 and revoked_at is null', [id]);
    assert.equal(live.length, 1);
    const [good, dead] = live[0].refresh_hash.endsWith('a') ? ['a', 'b'] : ['b', 'a'];
    assert.equal((await rotate(`p${i}${good}`, `p${i}c`)).length, 1);
    assert.deepEqual(await rotate(`p${i}${dead}`, `p${i}d`), []);
    assert.equal(await active(id), false);
  }
});

test('the old token and its replacement used at once always end the session', async () => {
  for (let i = 0; i < 10; i++) {
    const { id } = await signIn(`q${i}`);
    await rotate(`q${i}`, `q${i}a`);
    const results = await Promise.all([rotate(`q${i}`, `q${i}b`), rotate(`q${i}a`, `q${i}c`)]);
    assert.equal(results.flat().length, 1);
    assert.equal(await active(id), false);
  }
});

test('push tokens go when their session ends, whichever way', async () => {
  const phone = newPhone();
  const first = await signIn('e1', phone);
  const user = first.account;
  await as(user, "select app.create_profile('farmer', 'Maya', 'Kavre', 'Banepa', 'ne')");
  const tokens = async () => (await owner('select token from device_tokens where user_id = $1 order by 1', [user])).map((r) => r.token);
  const second = await signIn('e2', phone);
  const third = await signIn('e3', phone);
  for (const [s, token] of [[first, 'one'], [second, 'two'], [third, 'three']]) await registerToken(user, s.id, token);

  await as(null, 'select app.session_revoke($1)', [first.id]);
  assert.deepEqual(await tokens(), ['three', 'two']);
  await rotate('e2', 'e2b');
  await rotate('e2b', 'e2c');
  await rotate('e2', 'x'); // reuse
  assert.deepEqual(await tokens(), ['three']);
  await owner("update private.sessions set expires_at = now() - interval '1 second' where id = $1", [third.id]);
  await fails(registerToken(user, third.id, 'four'), 'unauthenticated');
  await fails(registerToken(user, first.id, 'four'), 'unauthenticated');
  await ageRequests(phone, '2 hours');
  const fourth = await signIn('e4', phone);
  await registerToken(user, fourth.id, 'four');
  assert.deepEqual(await tokens(), ['four']); // the expired session's token is cleared as well
  await as(null, 'select app.session_revoke_all($1)', [user]);
  assert.deepEqual(await tokens(), []);
});

test('signing out while a push token is being registered leaves no token', async () => {
  const { account, id } = await signIn('s1');
  await as(account, "select app.create_profile('farmer', 'Maya', 'Kavre', 'Banepa', 'ne')");
  const client = await api.connect();
  try {
    await client.query('begin');
    await client.query("select set_config('app.user_id', $1, true)", [account]);
    await client.query("select app.register_device_token($1, 'racing', 'ios')", [id]);
    const signOut = as(null, 'select app.session_revoke($1)', [id]);
    await new Promise((resolve) => setTimeout(resolve, 100));
    await client.query('commit');
    await signOut;
  } finally {
    client.release();
  }
  assert.deepEqual(await owner("select 1 from device_tokens where token = 'racing'"), []);
});

test('sessions last 60 days, and expired ones do not come back', async () => {
  const { id } = await signIn('c1');
  const [{ days }] = await owner('select extract(day from expires_at - created_at)::int as days from private.sessions where id = $1', [id]);
  assert.equal(days, 60);
  await owner("update private.sessions set expires_at = now() - interval '1 second' where id = $1", [id]);
  assert.equal(await active(id), false);
  assert.deepEqual(await rotate('c1', 'c2'), []);
});

test('sign out here, or everywhere', async () => {
  const phone = newPhone();
  const [one, two, other] = [await signIn('d1', phone), await signIn('d2', phone), await signIn('d3')];
  await as(null, 'select app.session_revoke($1)', [one.id]);
  assert.deepEqual([await active(one.id), await active(two.id)], [false, true]);
  await as(null, 'select app.session_revoke_all($1)', [one.account]);
  assert.deepEqual([await active(two.id), await active(other.id)], [false, true]);
  assert.deepEqual(await rotate('d2', 'd4'), []);
  await fails(as(null, "select app.session_create(gen_random_uuid(), 'e1', 'd')"), 'unauthenticated');
});
