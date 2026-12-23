import assert from 'node:assert/strict';
import { cp, mkdtemp, rename, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { after, before, test } from 'node:test';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { migrate } from '../migrate.mjs';
import { open } from './helpers.mjs';

const { owner, urls } = open(import.meta.url);
let folder;
const run = (options) => migrate({ ownerUrl: urls.ownerUrl, apiPassword: process.env.KISAN_API_PASSWORD,
  directory: pathToFileURL(`${folder}/`), ...options });

before(async () => {
  folder = await mkdtemp(join(tmpdir(), 'kisan-migrations-'));
  await cp(fileURLToPath(new URL('../migrations/', import.meta.url)), folder, { recursive: true });
});
after(() => rm(folder, { recursive: true, force: true }));

test('the runner applies each migration once and refuses changed history', async () => {
  assert.deepEqual(await run({ seed: true }), []);
  assert.deepEqual(await owner('select count(*)::int as n from produce_types'), [{ n: 24 }]);

  await writeFile(join(folder, '900_new.sql'), 'create table public.extra (id int);\n');
  const both = await Promise.all([run(), run()]);
  assert.deepEqual(both.flat(), ['900_new.sql']);

  await writeFile(join(folder, '900_new.sql'), 'create table public.extra (id int);\r\n');
  assert.deepEqual(await run(), []); // only the line ending differs
  await writeFile(join(folder, '900_new.sql'), 'create table public.extra (id bigint);\n');
  await assert.rejects(run(), /was changed after it was applied/);
  await writeFile(join(folder, '900_new.sql'), 'create table public.extra (id int);\n');

  await writeFile(join(folder, '100_late.sql'), 'select 1;');
  await assert.rejects(run(), /do not match/);
  await rename(join(folder, '100_late.sql'), join(folder, '901_broken.sql'));
  await writeFile(join(folder, '901_broken.sql'), 'create table public.half (id int); select broken;');
  await assert.rejects(run(), /901_broken/);
  assert.deepEqual(await owner("select to_regclass('public.half') as half"), [{ half: null }]);
  await rm(join(folder, '901_broken.sql'));
  await rm(join(folder, '900_new.sql'));
  await assert.rejects(run(), /do not match/);
});

test('a missing or weak API password stops the run', async () => {
  for (const apiPassword of [undefined, '', 'short', "quote'and a space in it"]) {
    await assert.rejects(run({ apiPassword }), /KISAN_API_PASSWORD/);
  }
});
