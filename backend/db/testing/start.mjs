// A fresh, migrated and seeded PostgreSQL for tests, without Docker.
//   import { startDatabase } from '../db/testing/start.mjs';
//   const db = await startDatabase({ port: 5545 });   // db.apiUrl, db.ownerUrl
//   await db.stop();
import { randomBytes } from 'node:crypto';
import { mkdtemp, rm } from 'node:fs/promises';
import { connect } from 'node:net';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';
import EmbeddedPostgres from 'embedded-postgres';
import pg from 'pg';
import { migrate } from '../migrate.mjs';

const portInUse = (port) => new Promise((resolve) => {
  const socket = connect({ port, host: '127.0.0.1' });
  socket.once('connect', () => { socket.destroy(); resolve(true); });
  socket.once('error', () => resolve(false));
});

export async function startDatabase({ port = 5544, seed = true } = {}) {
  if (await portInUse(port)) throw new Error(`Port ${port} is already in use`);
  const directory = await mkdtemp(join(tmpdir(), 'kisan-db-'));
  const [superPassword, ownerPassword, apiPassword] = [1, 2, 3].map(() => randomBytes(18).toString('hex'));
  const output = [];
  const server = new EmbeddedPostgres({
    databaseDir: join(directory, 'data'),
    port,
    password: superPassword,
    authMethod: 'scram-sha-256',
    initdbFlags: ['--encoding=UTF8', '--locale=C', '--no-sync'],
    // Speed over durability: the data is thrown away.
    postgresFlags: ['-c', 'fsync=off', '-c', 'listen_addresses=127.0.0.1'],
    onLog: (line) => output.push(line),
    onError: (error) => output.push(String(error)),
  });
  const url = (user, password, database) => `postgres://${user}:${password}@127.0.0.1:${port}/${database}`;
  const stop = async () => {
    await server.stop();
    await rm(directory, { recursive: true, force: true, maxRetries: 20, retryDelay: 100 });
  };

  /** Adds another migrated database to the same server. Call it one at a time. */
  async function createDatabase(name) {
    const admin = new pg.Client({ connectionString: url('postgres', superPassword, 'postgres') });
    await admin.connect();
    try {
      await admin.query(`create database ${admin.escapeIdentifier(name)} owner kisan_owner`);
    } finally {
      await admin.end();
    }
    const urls = {
      ownerUrl: url('kisan_owner', ownerPassword, name),
      apiUrl: url('kisan_api', apiPassword, name),
    };
    await migrate({ ownerUrl: urls.ownerUrl, apiPassword, seed });
    return urls;
  }

  try {
    await server.initialise();
    await server.start();
    const admin = new pg.Client({ connectionString: url('postgres', superPassword, 'postgres') });
    await admin.connect();
    // Not a superuser, which proves that the migrations do not need one.
    await admin.query(`create role kisan_owner login createrole password '${ownerPassword}'`);
    await admin.end();
    return { ...(await createDatabase('kisan')), apiPassword, port, createDatabase, stop };
  } catch (error) {
    await stop().catch(() => {});
    throw new Error(`Test database did not start: ${error?.message ?? output.join('')}`, { cause: error });
  }
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const db = await startDatabase({ port: Number(process.argv[2] ?? 5544) });
  console.log(`DATABASE_URL=${db.apiUrl}\nDATABASE_OWNER_URL=${db.ownerUrl}\nPress Ctrl+C to stop.`);
  process.once('SIGINT', async () => { await db.stop(); process.exit(0); });
  setInterval(() => {}, 60_000);
}
