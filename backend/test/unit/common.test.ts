import assert from 'node:assert/strict';
import { test } from 'node:test';
import pg from 'pg';
import { describeError, toApiError } from '../../src/common/error.filter.js';
import { readCursor, toPage } from '../../src/common/pagination.js';

const ID = '3f0c1d9a-6a55-4b7e-8d3f-0123456789ab';

test('a page gives a cursor only when more rows exist, and the cursor reads back', () => {
  const row = (n: number) => ({ id: ID, created_at: `2026-12-23T10:00:0${n}.123Z`, n });
  const page = toPage([row(3), row(2), row(1)], 2, ({ n }) => n);
  assert.deepEqual(page.items, [3, 2]);
  assert.deepEqual(readCursor(page.nextCursor!), { at: '2026-12-23T10:00:02.123Z', id: ID });
  assert.equal(toPage([row(1)], 2, ({ n }) => n).nextCursor, null);
});

test('a made-up cursor is refused', () => {
  for (const text of ['', 'x', `2026-99-99T10:00:00Z|${ID}`, `2026-12-23T10:00:00Z|1`, `now()|${ID}`]) {
    assert.throws(() => readCursor(Buffer.from(text).toString('base64url')), { code: 'validation_failed' });
  }
});

function databaseError(code: string, message: string) {
  return Object.assign(new pg.DatabaseError(message, message.length, 'error'), { code });
}

test('database errors become contract codes', () => {
  const codeOf = (code: string, message = 'x') => toApiError(databaseError(code, message)).code;
  assert.equal(codeOf('P0001', 'insufficient_stock'), 'insufficient_stock');
  assert.equal(codeOf('P0001', 'something else'), 'internal');
  assert.equal(codeOf('P0001', 'toString'), 'internal');
  assert.equal(codeOf('42501'), 'forbidden');
  assert.equal(codeOf('23514'), 'validation_failed');
  assert.equal(codeOf('53300'), 'internal');
});

test('logs and answers never repeat a database message', () => {
  const error = databaseError('53300', 'Key (phone)=(+9779812345678), lat 27.691234');
  for (const secret of ['98123', '27.69']) {
    assert.ok(!describeError(error).includes(secret));
    assert.ok(!toApiError(error).message.includes(secret));
  }
});
