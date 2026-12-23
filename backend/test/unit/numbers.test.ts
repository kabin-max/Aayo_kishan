import assert from 'node:assert/strict';
import { test } from 'node:test';
import { isAmount } from '../../src/common/numbers.js';

test('every amount with two decimals is accepted, in any notation', () => {
  for (let paisa = 1; paisa <= 10_000_000; paisa += 7) assert.ok(isAmount(paisa / 100), String(paisa));
  for (const value of [0.01, 0.07, 1.1, 1e2, 1e5, 99_999.99]) assert.ok(isAmount(value), String(value));
});

test('other amounts are refused, also in exponent notation', () => {
  const refused = [0, -0, -1, 1e-7, 1e-300, 5e-324, 0.001, 0.015, 1.005, 1.0000001, 100_000.01, 1e21, NaN, Infinity, '1', null, undefined, [1]];
  for (const value of refused) assert.equal(isAmount(value), false, String(value));
});
