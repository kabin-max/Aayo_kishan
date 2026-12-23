import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { open } from './helpers.mjs';

/** The shortcuts of helpers.mjs, plus signing in and sessions. */
export function openLogin(testUrl) {
  const shared = open(testUrl);
  const { owner, as, newPhone } = shared;
  const send = async (phone, { code = 'right', device = randomUUID(), trust = null } = {}) =>
    (await as(null, 'select app.otp_create($1, $2, $3, $4) as id', [phone, code, device, trust]))[0].id;
  const verify = async (challenge, code = 'right', trust = randomUUID()) =>
    (await as(null, 'select app.otp_verify($1, $2, $3) as id', [challenge, code, trust]))[0].id;
  const rotate = (from, to) => as(null, 'select * from app.session_rotate($1, $2)', [from, to]);
  /** A request with an access token of the given generation. */
  const active = async (session, generation = 1) =>
    (await as(null, 'select app.session_active($1, $2) as ok', [session, generation]))[0].ok;
  const tries = async (challenge) =>
    (await owner('select wrong_tries from private.otp_codes where id = $1', [challenge]))[0].wrong_tries;
  const settle = async (calls) => {
    const results = await Promise.allSettled(calls);
    assert.ok(results.every((r) => r.status === 'fulfilled' || r.reason.message === 'otp_rate_limited'));
    return results.filter((r) => r.status === 'fulfilled').length;
  };
  const ageRequests = (phone, interval) =>
    owner('update private.otp_requests set created_at = created_at - $2::interval where phone = $1', [phone, interval]);

  async function signIn(token, phone = newPhone(), trust = randomUUID()) {
    const account = await verify(await send(phone), 'right', trust);
    const [{ session_id: id, generation }] = await as(null, "select * from app.session_create($1, $2, 'device')", [account, token]);
    assert.equal(generation, 1);
    return { account, id, phone, trust };
  }

  return { ...shared, send, verify, rotate, active, tries, settle, ageRequests, signIn };
}
