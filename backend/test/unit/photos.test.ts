import assert from 'node:assert/strict';
import { mkdtemp, readdir, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { buffer } from 'node:stream/consumers';
import { after, test } from 'node:test';
import sharp from 'sharp';
import { processPhoto } from '../../src/photos/photo.processor.js';
import { LocalPhotoStorage } from '../../src/photos/photo.storage.js';
import { photoWithGps, plainPhoto } from '../helpers/photos.js';

const folder = await mkdtemp(join(tmpdir(), 'kisan-photos-'));
after(() => rm(folder, { recursive: true, force: true }));
const storage = new LocalPhotoStorage({ uploadDir: folder, publicBaseUrl: 'http://api.test' });
const USER = '3f0c1d9a-6a55-4b7e-8d3f-0123456789ab';
const KEY = `${USER}/${USER}.webp`;

test('EXIF is removed after its orientation is applied', async () => {
  const input = await photoWithGps();
  const before = await sharp(input).metadata();
  assert.ok(before.exif?.includes('SecretCamera') && before.orientation === 6, 'the test photo needs EXIF');
  const metadata = await sharp(await processPhoto(input)).metadata();
  assert.equal(metadata.exif, undefined);
  assert.equal(metadata.orientation, undefined);
  assert.equal(metadata.format, 'webp');
  assert.deepEqual([metadata.width, metadata.height], [40, 60]); // 60 x 40, turned
});

test('JPEG, PNG and WebP are accepted; large photos are made smaller', async () => {
  for (const format of ['jpeg', 'png', 'webp'] as const) {
    const output = await sharp(await processPhoto(await plainPhoto(format, 2000, 1000))).metadata();
    assert.deepEqual([output.width, output.height], [1600, 800], format);
  }
});

test('other formats, broken photos and pixel bombs are refused', async () => {
  const jpeg = await plainPhoto('jpeg', 300, 300);
  const refused = [
    Buffer.alloc(0),
    Buffer.from('<svg xmlns="http://www.w3.org/2000/svg" width="9" height="9"/>'),
    await sharp(jpeg).gif().toBuffer(),
    await sharp(jpeg).tiff().toBuffer(),
    jpeg.subarray(0, 40),
    jpeg.subarray(0, jpeg.length / 2),
    Buffer.concat([Buffer.from([0xff, 0xd8, 0xff]), Buffer.from('<?php echo 1; ?>')]),
  ];
  for (const content of refused) await assert.rejects(processPhoto(content), { code: 'photo_type' });
  await assert.rejects(processPhoto(await plainPhoto('png', 6000, 5000)), { code: 'photo_too_large' });
});

test('photos are stored and read back; a missing one is null', async () => {
  await storage.save(KEY, Buffer.from('photo'));
  assert.equal((await buffer((await storage.read(KEY))!)).toString(), 'photo');
  assert.deepEqual(await readdir(join(folder, USER)), [`${USER}.webp`]);
  assert.equal(await storage.read(KEY.replace('.webp', '.jpg')), null);
  assert.equal(storage.publicUrl(KEY), `http://api.test/photos/${KEY}`);
});

test('no key can leave the upload folder', async () => {
  const bad = ['../x.webp', `${USER}/../../x.webp`, `${USER}\\..\\x.webp`, 'C:/x.webp', '/etc/passwd', `${KEY}\n`, `${KEY}\0`, KEY.toUpperCase(), `${USER}/${USER}.html`];
  for (const key of bad) {
    await assert.rejects(storage.save(key, Buffer.from('x')), /Invalid photo key/);
    assert.equal(await storage.read(key), null);
  }
});
