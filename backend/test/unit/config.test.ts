import assert from 'node:assert/strict';
import { test } from 'node:test';
import { DevelopmentSmsSender } from '../../src/auth/sms.js';
import { loadConfig } from '../../src/config/config.js';

const good = {
  NODE_ENV: 'development',
  DATABASE_URL: 'postgresql://kisan_api:x@localhost/kisan',
  ACCESS_TOKEN_SECRET: 'q8Zt2Lw9XvB4nM7cR1kY6pH3sD5fG0jA',
  OTP_SECRET: 'Jh5Tz8Qm2Wc7Vb4Nk9Xr1Lp6Sd3Fg0Ya',
};

test('development settings load, with safe defaults', () => {
  const config = loadConfig({ ...good, OTP_TEST_CODE: '123456' });
  assert.equal(config.otpTestCode, '123456');
  assert.equal(config.firebase, null);
  assert.equal(config.trustProxyHops, 0);
});

test('production, also when NODE_ENV is missing, refuses test codes and the development SMS sender', () => {
  for (const NODE_ENV of ['production', '', undefined]) {
    assert.throws(
      () => loadConfig({ ...good, NODE_ENV, PUBLIC_BASE_URL: 'https://api.test', OTP_TEST_CODE: '123456' }),
      (error: Error) => /OTP_TEST_CODE is not/.test(error.message) && /sends no messages/.test(error.message),
    );
  }
});

test('weak, missing and equal secrets are refused, and never shown', () => {
  assert.throws(() => loadConfig({ ...good, OTP_SECRET: '' }), /OTP_SECRET must have/);
  assert.throws(() => loadConfig({ ...good, OTP_SECRET: good.ACCESS_TOKEN_SECRET }), /must differ/);
  const weak = 'a'.repeat(40);
  assert.throws(
    () => loadConfig({ ...good, NODE_ENV: 'production', OTP_SECRET: weak }),
    (error: Error) => /OTP_SECRET looks/.test(error.message) && !error.message.includes(weak),
  );
});

test('production needs https, and unknown modes are refused', () => {
  assert.throws(() => loadConfig({ ...good, NODE_ENV: 'production', PUBLIC_BASE_URL: 'http://a.test' }), /https/);
  assert.throws(() => loadConfig({ ...good, NODE_ENV: 'prod' }), /NODE_ENV/);
});

test('the development SMS sender refuses production by itself', () => {
  const config = loadConfig(good);
  config.production = true;
  assert.throws(() => new DevelopmentSmsSender(config), /must not run in production/);
});
