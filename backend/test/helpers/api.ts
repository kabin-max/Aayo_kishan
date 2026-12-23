import { randomBytes, randomInt, randomUUID } from 'node:crypto';
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
import { Logger } from '@nestjs/common';
import pg from 'pg';
import { createApp } from '../../src/app.js';
import { loadConfig } from '../../src/config/config.js';
import { Database } from '../../src/database/database.js';
import type { PushMessage } from '../../src/notifications/push.js';
import { ExpiryJob } from '../../src/orders/expiry.job.js';
import { plainPhoto } from './photos.js';

/** Everything any server of this test run has logged. Errors are also shown. */
export const logged: string[] = [];
const keep = (...parts: unknown[]) => void logged.push(parts.join(' '));
const show = (...parts: unknown[]) => {
  keep(...parts);
  console.error(...parts);
};
Logger.overrideLogger({ log: keep, warn: keep, error: show, fatal: show });

export interface TestDatabase {
  apiUrl: string;
  ownerUrl: string;
  stop(): Promise<void>;
}

/** Plain JavaScript owned by the database part, so it is loaded at run time. */
export async function startDatabase(): Promise<TestDatabase> {
  const module = await import(pathToFileURL(resolve('db/testing/start.mjs')).href);
  return module.startDatabase({ port: 5545 });
}

export interface Answer {
  status: number;
  text: string;
  headers: Headers;
  body: any;
}

export interface CallOptions {
  token?: string;
  ip?: string;
}

export type Api = Awaited<ReturnType<typeof startApi>>;

export const newIp = () => `10.${randomInt(256)}.${randomInt(256)}.${randomInt(256)}`;

export async function startApi(db: TestDatabase, extra: Record<string, string> = {}) {
  const uploadDir = await mkdtemp(join(tmpdir(), 'kisan-api-'));
  const messages = new Map<string, string>();
  const pushes: PushMessage[] = [];
  const delay = { sms: 0 };
  const config = loadConfig({
    NODE_ENV: 'test',
    PORT: '0',
    DATABASE_URL: db.apiUrl,
    ACCESS_TOKEN_SECRET: randomBytes(32).toString('hex'),
    OTP_SECRET: randomBytes(32).toString('hex'),
    UPLOAD_DIR: uploadDir,
    TRUST_PROXY_HOPS: '1', // The tests act as the proxy, to have many addresses.
    EXPIRY_JOB_SECONDS: '3600',
    ...extra,
  });
  const app = await createApp(config, {
    sms: {
      async send(phone, text) {
        messages.set(phone, text);
        if (delay.sms) await new Promise((resolve) => setTimeout(resolve, delay.sms));
      },
    },
    push: {
      enabled: true,
      async send(message) {
        if (message.token === 'broken-device') throw new Error('push service is down');
        pushes.push(message);
      },
    },
  });
  // The checks on the database role run here.
  await app.listen(0, '127.0.0.1').catch(async (error) => {
    await rm(uploadDir, { recursive: true, force: true });
    throw error;
  });
  const url = `http://127.0.0.1:${(app.getHttpServer().address() as { port: number }).port}`;

  async function call(method: string, path: string, body?: unknown, options: CallOptions = {}): Promise<Answer> {
    const form = body instanceof FormData;
    const response = await fetch(url + path, {
      method,
      headers: {
        'x-forwarded-for': options.ip ?? newIp(),
        ...(options.token && { authorization: `Bearer ${options.token}` }),
        ...(body !== undefined && !form && { 'content-type': 'application/json' }),
      },
      body: body === undefined ? undefined : form ? body : JSON.stringify(body),
    });
    const text = await response.text();
    const json = response.headers.get('content-type')?.includes('json');
    return { status: response.status, text, headers: response.headers, body: json ? JSON.parse(text) : null };
  }

  return {
    url,
    config,
    pushes,
    delay,
    call,
    codeFor: (phone: string) => /\d{6}/.exec(messages.get(phone) ?? '')?.[0] ?? '',
    runExpiryJob: () => app.get(ExpiryJob, { strict: false }).run(),
    settled: () => app.get(Database, { strict: false }).settled(),
    async stop() {
      await app.close();
      await rm(uploadDir, { recursive: true, force: true });
    },
  };
}

export const newPhone = () => `+9779${String(randomInt(1e9)).padStart(9, '0')}`;

/** A signed-in person. Remembers every answer, to search them for leaks. */
export class Person {
  readonly phone = newPhone();
  readonly deviceId = randomUUID();
  readonly answers: Answer[] = [];
  id = '';
  accessToken = '';
  refreshToken = '';
  deviceToken = '';

  constructor(readonly api: Api) {}

  async signIn(): Promise<Answer> {
    const { phone, deviceId, deviceToken } = this;
    const asked = await this.api.call('POST', '/v1/auth/otp', { phone, deviceId, ...(deviceToken && { deviceToken }) });
    const answer = await this.api.call('POST', '/v1/auth/verify', {
      challengeId: asked.body.challengeId,
      deviceId,
      code: this.api.codeFor(phone),
    });
    this.answers.push(answer);
    this.accessToken = answer.body.accessToken;
    this.refreshToken = answer.body.refreshToken;
    this.deviceToken = answer.body.deviceToken;
    return answer;
  }

  async call(method: string, path: string, body?: unknown, ip?: string): Promise<Answer> {
    const answer = await this.api.call(method, path, body, { token: this.accessToken, ip });
    this.answers.push(answer);
    return answer;
  }

  sees(text: string): boolean {
    return this.answers.some((answer) => answer.text.includes(text));
  }

  async upload(content: Buffer, name = 'photo.jpg', type = 'image/jpeg'): Promise<Answer> {
    const form = new FormData();
    form.set('file', new Blob([new Uint8Array(content)], { type }), name);
    return this.call('POST', '/v1/photos', form);
  }
}

export async function newPerson(api: Api, role: 'farmer' | 'consumer'): Promise<Person> {
  const person = new Person(api);
  await person.signIn();
  const answer = await person.call('POST', '/v1/profile', {
    role,
    fullName: role === 'farmer' ? 'Sita Tamang' : 'Ram Shrestha',
    district: 'Kavre',
    municipality: 'Banepa',
    language: 'ne',
  });
  if (answer.status !== 201) throw new Error(`No profile: ${answer.text}`);
  person.id = answer.body.id;
  return person;
}

/** With every digit a phone can send. */
export const FARM = { lat: 27.691234567890123, lng: 85.34123456789012 };

export function listingBody(photoKey: string, change: Record<string, unknown> = {}) {
  return {
    id: randomUUID(),
    produceTypeId: 1,
    quantityKg: 10,
    pricePerKg: 80.5,
    photoKey,
    district: 'Kavre',
    municipality: 'Banepa',
    ...FARM,
    availableUntil: new Date(Date.now() + 5 * 86_400_000).toISOString().slice(0, 10),
    ...change,
  };
}

export async function newPhotoKey(farmer: Person): Promise<string> {
  const answer = await farmer.upload(await plainPhoto('jpeg', 60, 40));
  if (answer.status !== 201) throw new Error(`No photo: ${answer.text}`);
  return answer.body.photoKey;
}

/** How many of the calls pass before a limit. Small groups: Windows refuses hundreds of connections at once. */
export async function countPassed(calls: number, call: (i: number) => Promise<Answer>): Promise<number> {
  let passed = 0;
  for (let start = 0; start < calls; start += 20) {
    const group = Array.from({ length: Math.min(20, calls - start) }, (_, i) => call(start + i));
    passed += (await Promise.all(group)).filter(({ status }) => status !== 429).length;
  }
  return passed;
}

export async function newListing(farmer: Person): Promise<string> {
  const answer = await farmer.call('POST', '/v1/listings', listingBody(await newPhotoKey(farmer)));
  if (answer.status !== 201) throw new Error(`No listing: ${answer.text}`);
  return answer.body.id;
}

/** For setup that no user can do, such as making a request overdue. */
export async function asOwner(db: TestDatabase, sql: string, params: unknown[]): Promise<unknown[]> {
  const client = new pg.Client({ connectionString: db.ownerUrl });
  await client.connect();
  try {
    return (await client.query(sql, params)).rows;
  } finally {
    await client.end();
  }
}
