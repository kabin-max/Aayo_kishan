import assert from 'node:assert/strict';
import { generateKeyPairSync } from 'node:crypto';
import { test } from 'node:test';
import { decodeJwt } from 'jose';
import { FirebasePushSender } from '../../src/notifications/firebase.sender.js';
import { textFor } from '../../src/notifications/push.js';

const { privateKey } = generateKeyPairSync('rsa', { modulusLength: 2048 });
const account = {
  projectId: 'kisan-test',
  clientEmail: 'push@kisan-test.example',
  privateKey: privateKey.export({ type: 'pkcs8', format: 'pem' }).toString(),
};
const message = {
  token: 'device-token',
  ...textFor('accepted', 'en'),
  data: { orderId: 'order-1', event: 'accepted' as const },
};

test('Firebase: one access token for several messages, and the expected message', async () => {
  const calls: { url: string; init: RequestInit }[] = [];
  const sender = new FirebasePushSender(account, async (url, init) => {
    calls.push({ url: String(url), init: init! });
    return Response.json(String(url).includes('oauth2') ? { access_token: 'google-token' } : {});
  });
  await Promise.all([sender.send(message), sender.send(message)]);

  const [login, ...sends] = calls;
  assert.equal(login!.url, 'https://oauth2.googleapis.com/token');
  const claims = decodeJwt((login!.init.body as URLSearchParams).get('assertion')!);
  assert.equal(claims.iss, account.clientEmail);
  assert.equal(claims.scope, 'https://www.googleapis.com/auth/firebase.messaging');
  assert.equal(sends.length, 2);
  assert.equal(sends[0]!.url, 'https://fcm.googleapis.com/v1/projects/kisan-test/messages:send');
  assert.equal(new Headers(sends[0]!.init.headers).get('authorization'), 'Bearer google-token');
  const sent = JSON.parse(String(sends[0]!.init.body)).message;
  assert.equal(sent.token, 'device-token');
  assert.deepEqual(sent.data, message.data);
});

test('Firebase: a refused message is an error that does not repeat the device token', async () => {
  const sender = new FirebasePushSender(account, async (url) =>
    String(url).includes('oauth2')
      ? Response.json({ access_token: 't' })
      : new Response('bad device-token', { status: 404 }),
  );
  await assert.rejects(sender.send(message), (error: Error & { code: string }) => {
    return error.code === 'HTTP 404' && !String(error.stack).includes('device-token');
  });
});

test('texts follow the language, with Nepali as the default', () => {
  assert.match(textFor('expired', 'ne').title, /म्याद/);
  assert.equal(textFor('expired', 'en').title, 'Request expired');
  assert.equal(textFor('expired', 'xx').title, textFor('expired', 'ne').title);
});
