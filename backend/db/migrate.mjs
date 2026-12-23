// Applies migrations/*.sql in order, each in its own transaction.
// Environment: DATABASE_OWNER_URL, KISAN_API_PASSWORD. Option: --seed.
import { createHash, createHmac, pbkdf2Sync, randomBytes } from 'node:crypto';
import { readdir, readFile } from 'node:fs/promises';
import { pathToFileURL } from 'node:url';
import pg from 'pg';

const here = new URL('./', import.meta.url);
const LOCK = 5544001;

/** SCRAM form of a password, so that the plain text never reaches the server or its logs. */
function scram(password) {
  if (!/^[\x21-\x7e]{16,}$/.test(password ?? '')) {
    throw new Error('KISAN_API_PASSWORD must be at least 16 printable ASCII characters, without spaces');
  }
  const salt = randomBytes(16);
  const salted = pbkdf2Sync(password, salt, 4096, 32, 'sha256');
  const hmac = (text) => createHmac('sha256', salted).update(text).digest();
  const stored = createHash('sha256').update(hmac('Client Key')).digest('base64');
  return `SCRAM-SHA-256$4096:${salt.toString('base64')}$${stored}:${hmac('Server Key').toString('base64')}`;
}

async function readMigrations(directory) {
  const names = (await readdir(directory)).filter((name) => name.endsWith('.sql')).sort();
  return Promise.all(names.map(async (name) => {
    // Same checksum whether git checked the file out with LF or CRLF.
    const sql = (await readFile(new URL(name, directory), 'utf8')).replaceAll('\r\n', '\n');
    return { name, sql, checksum: createHash('sha256').update(sql).digest('hex') };
  }));
}

async function transaction(client, work) {
  await client.query('begin');
  try {
    await work();
    await client.query('commit');
  } catch (error) {
    await client.query('rollback');
    throw error;
  }
}

/** Returns the names of the migrations that were applied now. */
export async function migrate({
  ownerUrl, apiPassword, seed = false, directory = new URL('migrations/', here), log = () => {},
}) {
  const verifier = scram(apiPassword);
  const files = await readMigrations(directory);
  const client = new pg.Client({ connectionString: ownerUrl });
  await client.connect();
  try {
    await client.query('select pg_advisory_lock($1)', [LOCK]);
    await client.query(`create schema if not exists migrations;
      create table if not exists migrations.applied (
        name text primary key, checksum text not null, applied_at timestamptz not null default now())`);
    const { rows } = await client.query('select name, checksum from migrations.applied order by name');
    for (const [i, row] of rows.entries()) {
      if (files[i]?.name !== row.name) {
        throw new Error(`Migration files do not match the database near "${row.name}": a file is missing, or was added before it`);
      }
      if (files[i].checksum !== row.checksum) {
        throw new Error(`Migration "${row.name}" was changed after it was applied. Add a new migration instead`);
      }
    }
    const pending = files.slice(rows.length);
    for (const { name, sql, checksum } of pending) {
      await transaction(client, async () => {
        await client.query(sql);
        await client.query('insert into migrations.applied (name, checksum) values ($1, $2)', [name, checksum]);
      }).catch((error) => { throw new Error(`Migration "${name}" failed: ${error.message}`, { cause: error }); });
      log(`applied ${name}`);
    }
    await client.query(`alter role kisan_api password '${verifier}'`);
    if (seed) {
      const sql = await readFile(new URL('seed.sql', here), 'utf8');
      await transaction(client, () => client.query(sql));
      log('seeded');
    }
    return pending.map(({ name }) => name);
  } finally {
    await client.end();
  }
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const { DATABASE_OWNER_URL: ownerUrl, KISAN_API_PASSWORD: apiPassword } = process.env;
  try {
    if (!ownerUrl) throw new Error('Set DATABASE_OWNER_URL');
    const applied = await migrate({ ownerUrl, apiPassword, seed: process.argv.includes('--seed'), log: console.log });
    if (!applied.length) console.log('already up to date');
  } catch (error) {
    console.error(error.message);
    process.exitCode = 1;
  }
}
