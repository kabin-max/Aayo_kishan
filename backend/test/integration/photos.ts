import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { readdir } from 'node:fs/promises';
import { request } from 'node:http';
import { join } from 'node:path';
import { test } from 'node:test';
import sharp from 'sharp';
import { asOwner, listingBody, newPerson, newPhotoKey } from '../helpers/api.js';
import { photoWithGps, plainPhoto } from '../helpers/photos.js';
import type { Context } from './api.test.js';

export function photoTests(context: Context): void {
  test('a photo is stored without EXIF, under its owner, and can be opened', async () => {
    const farmer = await newPerson(context.api, 'farmer');
    // The name and type sent by the client are ignored.
    const answer = await farmer.upload(await photoWithGps(), '../../evil.html', 'text/html');
    assert.equal(answer.status, 201);
    assert.match(answer.body.photoKey, new RegExp(`^${farmer.id}/[0-9a-f-]{36}\\.webp$`));
    assert.ok(answer.body.photoUrl.endsWith(`/photos/${answer.body.photoKey}`));

    const response = await fetch(`${context.api.url}/photos/${answer.body.photoKey}`);
    assert.equal(response.headers.get('content-type'), 'image/webp');
    assert.equal(response.headers.get('x-content-type-options'), 'nosniff');
    assert.match(response.headers.get('cache-control') ?? '', /max-age=3600$/);
    const photo = Buffer.from(await response.arrayBuffer());
    const metadata = await sharp(photo).metadata();
    assert.deepEqual([metadata.exif, metadata.width, metadata.height], [undefined, 40, 60]);
    assert.equal(photo.includes('SecretCamera'), false);
  });

  test('wrong and oversized uploads are refused', async () => {
    const farmer = await newPerson(context.api, 'farmer');
    const upload = async (content: Buffer) => {
      const { status, body } = await farmer.upload(content);
      return [status, body.error?.code];
    };
    const photo = await plainPhoto('jpeg', 60, 40);
    const limit = 2 * 1024 * 1024;
    const padded = (size: number) => Buffer.concat([photo, Buffer.alloc(size - photo.length)]);
    assert.deepEqual(await upload(Buffer.from('<svg xmlns="http://www.w3.org/2000/svg"/>')), [415, 'photo_type']);
    assert.deepEqual(await upload(padded(limit + 1)), [413, 'photo_too_large']);
    assert.deepEqual(await upload(padded(20 * 1024 * 1024)), [413, 'photo_too_large']);
    assert.deepEqual(await upload(padded(limit - 1)), [201, undefined]);

    assert.equal((await farmer.call('POST', '/v1/photos', {})).body.error.code, 'validation_failed');
    const form = new FormData();
    form.set('userId', 'someone-else');
    form.set('file', new Blob([new Uint8Array(photo)]), 'a.jpg');
    assert.equal((await farmer.call('POST', '/v1/photos', form)).body.error.code, 'validation_failed');
  });

  test('only a signed-in farmer uploads, and paths cannot leave the folder', async () => {
    const { api } = context;
    const consumer = await newPerson(api, 'consumer');
    assert.equal((await consumer.upload(await plainPhoto('png', 9, 9))).body.error.code, 'wrong_role');
    assert.equal((await api.call('POST', '/v1/photos', {})).status, 401);
    const outside = ['..%2F..%2Fpackage.json/x.webp', '%2e%2e%2f/.env', `${consumer.id}/..%5c.env`, `${consumer.id}/${randomUUID()}.webp`];
    for (const path of outside) {
      const { status, body } = await api.call('GET', `/photos/${path}`);
      assert.deepEqual([status, body.error.code], [404, 'not_found'], path);
    }
  });

  test('a closed listing keeps its photo; a hidden one or a suspended farmer loses it', async () => {
    const { api, db } = context;
    const [first, second] = await Promise.all([newPerson(api, 'farmer'), newPerson(api, 'farmer')]);
    const see = async (key: string) => (await api.call('GET', `/photos/${key}`)).status;
    const [firstKey, secondKey] = await Promise.all([newPhotoKey(first), newPhotoKey(second)]);
    const listing = listingBody(firstKey);
    assert.equal((await first.call('POST', '/v1/listings', listing)).status, 201);
    assert.equal((await second.call('POST', '/v1/listings', listingBody(secondKey))).status, 201);

    assert.equal((await first.call('POST', `/v1/listings/${listing.id}/close`)).status, 204);
    assert.equal((await first.call('GET', '/v1/listings/mine')).body.items[0].status, 'closed');
    assert.deepEqual([await see(firstKey), await see(secondKey)], [200, 200]);

    await asOwner(db, "update public.listings set status = 'hidden' where id = $1", [listing.id]);
    await asOwner(db, 'update public.profiles set is_suspended = true where id = $1', [second.id]);
    assert.deepEqual([await see(firstKey), await see(secondKey)], [404, 404]);
    const again = await first.call('POST', '/v1/listings', listingBody(firstKey));
    assert.deepEqual([again.status, again.body.error.code], [400, 'validation_failed']);
  });

  test('a farmer suspended while uploading cannot save the photo', async () => {
    const { api, db } = context;
    const farmer = await newPerson(api, 'farmer');
    const photo = await plainPhoto('jpeg', 60, 40);
    const head = '--x\r\nContent-Disposition: form-data; name="file"; filename="a.jpg"\r\nContent-Type: image/jpeg\r\n\r\n';
    const answer = await new Promise<string>((resolve, reject) => {
      const upload = request(`${api.url}/v1/photos`, {
        method: 'POST',
        headers: { authorization: `Bearer ${farmer.accessToken}`, 'content-type': 'multipart/form-data; boundary=x' },
      });
      upload.on('error', reject);
      upload.on('response', (response) => {
        let text = '';
        response.on('data', (part) => (text += part)).on('end', () => resolve(`${response.statusCode} ${text}`));
      });
      upload.write(head);
      upload.write(photo.subarray(0, 50));
      // The first check has passed by then; the rest of the photo is still on its way.
      setTimeout(async () => {
        await asOwner(db, 'update public.profiles set is_suspended = true where id = $1', [farmer.id]);
        upload.write(photo.subarray(50));
        upload.end('\r\n--x--\r\n');
      }, 500);
    });
    assert.match(answer, /^403 .*"suspended"/);
    await assert.rejects(readdir(join(api.config.uploadDir, farmer.id)), { code: 'ENOENT' });
  });
}
