import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { test } from 'node:test';
import { fails } from './helpers.mjs';
import { openLogin } from './login.mjs';

const { owner, as, newPhone, send, verify, tries, settle, ageRequests, signIn } =
  openLogin(import.meta.url);

test('a code works once, and the same phone keeps its account', async () => {
  const phone = newPhone();
  const first = await send(phone);
  const account = await verify(first);
  assert.match(account, /^[0-9a-f-]{36}$/);
  assert.equal(await verify(first), null);
  assert.equal(await verify(await send(phone, { code: 'next' }), 'next'), account);
  assert.equal(await verify(randomUUID()), null);
  assert.equal(await verify(null), null);
});

test('a code used twice at the same moment works once', async () => {
  const challenge = await send(newPhone());
  const results = await Promise.all([verify(challenge), verify(challenge)]);
  assert.equal(results.filter(Boolean).length, 1);
});

test('a code dies after 5 minutes, but not because of a newer one', async () => {
  const phone = newPhone();
  const [late, old, fresh] = [await send(phone), await send(phone, { code: 'old' }), await send(phone, { code: 'new' })];
  const [{ seconds }] = await owner('select extract(epoch from expires_at - created_at)::int as seconds from private.otp_codes where id = $1', [late]);
  assert.equal(seconds, 300);
  await owner("update private.otp_codes set expires_at = now() - interval '1 second' where id = $1", [late]);
  assert.equal(await verify(late), null);
  assert.equal(await verify(old, 'new'), null); // each code opens only its own challenge
  assert.ok(await verify(old, 'old'));
  assert.ok(await verify(fresh, 'new'));
});

test('failed tries persist, the third ends the challenge, and others are untouched', async () => {
  const phone = newPhone();
  const [attacked, mine] = [await send(phone), await send(phone)];
  for (let i = 0; i < 2; i++) assert.equal(await verify(attacked, 'wrong'), null);
  assert.equal(await tries(attacked), 2);
  assert.equal(await verify(attacked, 'wrong'), null);
  assert.equal(await verify(attacked), null);
  assert.equal(await tries(mine), 0);
  for (let i = 0; i < 2; i++) await verify(mine, 'wrong');
  assert.ok(await verify(mine));
});

test('parallel guesses cannot pass the limit', async () => {
  const challenge = await send(newPhone());
  await Promise.all(Array.from({ length: 8 }, () => verify(challenge, 'wrong')));
  assert.equal(await tries(challenge), 3);
  assert.equal(await verify(challenge), null);
});

test('five codes an hour per phone and per device, also in parallel', async () => {
  const phone = newPhone();
  assert.equal(await settle(Array.from({ length: 8 }, () => send(phone))), 5);
  await ageRequests(phone, '61 minutes');
  await send(phone);
  assert.equal(await settle(Array.from({ length: 8 }, () => send(newPhone(), { device: 'one-device' }))), 5);
  await fails(send(newPhone(), { device: 'one-device' }), 'otp_rate_limited');
});

test('ten codes a day per phone, so guessing has a long-term cap', async () => {
  const phone = newPhone();
  let sent = 0;
  for (let hour = 0; hour < 5; hour++) {
    sent += await settle(Array.from({ length: 6 }, () => send(phone)));
    await ageRequests(phone, '61 minutes');
  }
  assert.equal(sent, 10);
  await ageRequests(phone, '20 hours');
  await send(phone);
});

test('attack: strangers use up the codes and tries, and the owner still signs in from a trusted device', async () => {
  const { account, phone, trust } = await signIn('attack-1');
  const strangers = [];
  for (let i = 0; i < 4; i++) strangers.push(await send(phone));
  await fails(send(phone), 'otp_rate_limited');

  const mine = await send(phone, { trust });
  await Promise.all(strangers.flatMap((c) => [1, 2, 3, 4].map(() => verify(c, 'wrong'))));
  assert.equal(await verify(mine), account);

  // The daily cap does not reach the trusted device either.
  await ageRequests(phone, '2 hours');
  assert.equal(await settle(Array.from({ length: 5 }, () => send(phone))), 5);
  await ageRequests(phone, '2 hours');
  await fails(send(phone), 'otp_rate_limited');
});

test('a trusted device has five codes an hour of its own, which signing in does not reset', async () => {
  const { account, phone, trust } = await signIn('own-1');
  assert.equal(await settle(Array.from({ length: 4 }, () => send(phone, { trust }))), 4);
  assert.equal(await verify(await send(phone, { trust }), 'right', 'own-next'), account);
  await fails(send(phone, { trust: 'own-next' }), 'otp_rate_limited');
  // Its codes did not use the shared allowance: one went to the first sign-in.
  assert.equal(await settle(Array.from({ length: 6 }, () => send(phone))), 4);
});

test('a trusted device has ten codes a day, so a stolen device token cannot guess for long', async () => {
  const { phone, trust } = await signIn('daily-1');
  for (let i = 0; i < 2; i++) {
    assert.equal(await settle(Array.from({ length: 5 }, () => send(phone, { trust }))), 5);
    await ageRequests(phone, '2 hours');
  }
  await fails(send(phone, { trust }), 'otp_rate_limited');
  await ageRequests(phone, '1 day');
  await send(phone, { trust });
});

test('a wrong, foreign, replaced, old or missing device token gives the same answer', async () => {
  const foreign = await signIn('foreign-1');
  const outcome = async (spoil) => {
    const me = await signIn(randomUUID());
    const trust = await spoil(me);
    const seen = [];
    for (let i = 0; i < 6; i++) {
      seen.push(await send(me.phone, { trust }).then((id) => /^[0-9a-f-]{36}$/.test(id), (e) => [e.code, e.message, e.detail, e.hint]));
    }
    return seen;
  };
  const missing = await outcome(() => null);
  assert.deepEqual(missing.slice(0, 5), [true, true, true, true, ['P0001', 'otp_rate_limited', undefined, undefined]]);
  assert.deepEqual(await outcome(() => 'nonsense'), missing);
  assert.deepEqual(await outcome(() => ''), missing);
  assert.deepEqual(await outcome(() => foreign.trust), missing);
  assert.deepEqual(await outcome(async (me) => {
    await verify(await send(me.phone, { trust: me.trust }), 'right');
    return me.trust; // replaced by that sign-in
  }), missing);
  assert.deepEqual(await outcome(async (me) => {
    await owner("update private.trusted_devices set last_used_at = now() - interval '181 days' where trust_hash = $1", [me.trust]);
    return me.trust;
  }), missing);
});

test('a wrong code earns no trust, and an account keeps its newest 5 devices', async () => {
  const phone = newPhone();
  await verify(await send(phone), 'wrong', 'unearned');
  assert.deepEqual(await owner("select 1 from private.trusted_devices where trust_hash = 'unearned'"), []);
  const names = [];
  for (let i = 0; i < 4; i++) names.push((await signIn(randomUUID(), phone, `many-${i}`)).trust);
  await ageRequests(phone, '2 hours');
  const challenges = [];
  for (let i = 4; i < 7; i++) challenges.push(await send(phone));
  await Promise.all(challenges.map((c, i) => verify(c, 'right', `many-${i + 4}`)));
  const left = await owner("select trust_hash from private.trusted_devices where trust_hash like 'many-%' order by 1");
  assert.deepEqual(left.map((r) => r.trust_hash), ['many-2', 'many-3', 'many-4', 'many-5', 'many-6']);
});

test('bad login input is refused and old traces are deleted', async () => {
  for (const phone of ['9800000000', '+9771234567890', '+97798000000001', '+9779800000000\n', null]) {
    await fails(send(phone), 'validation_failed');
  }
  await fails(send(newPhone(), { code: '' }), 'validation_failed');
  const phone = newPhone();
  const challenge = await send(phone);
  await owner("update private.otp_codes set created_at = now() - interval '2 days' where id = $1", [challenge]);
  await ageRequests(phone, '2 days');
  await send(newPhone());
  assert.deepEqual(await owner(`select 1 from private.otp_codes where phone = $1
    union all select 1 from private.otp_requests where phone = $1`, [phone]), []);
});

test('profiles: phone from the account, no admins, once only', async () => {
  const phone = newPhone();
  const { account } = await signIn('f1', phone);
  const create = (role, name = 'Hari', language = 'ne') =>
    as(account, "select * from app.create_profile($1, $2, 'Kavre', 'Banepa', $3)", [role, name, language]);
  await fails(as(account, "select app.log_event('view', 1, null)"), 'profile_required');
  for (const args of [['admin'], [null], ['farmer', '  '], ['farmer', 'x'.repeat(81)], ['farmer', 'Hari', 'fr']]) {
    await fails(create(...args), 'validation_failed');
  }
  const [row] = await create('farmer');
  assert.deepEqual([row.id, row.phone, row.role, row.is_suspended], [account, phone, 'farmer', false]);
  await fails(create('consumer'), 'profile_exists');
});
