import sharp from 'sharp';
import { ApiError } from '../common/errors.js';

const MAX_PIXELS = 25_000_000;
const MAX_SIDE = 1600;

// The image library knows many formats. Leave only the three we accept.
sharp.block({ operation: ['VipsForeignLoad'] });
sharp.unblock({
  operation: ['VipsForeignLoadJpegBuffer', 'VipsForeignLoadPngBuffer', 'VipsForeignLoadWebpBuffer'],
});
sharp.cache(false);

/**
 * Decodes the photo and writes a new one. The file name and content type sent
 * by the client are ignored. EXIF, with its GPS position, is not copied.
 */
export async function processPhoto(content: Buffer): Promise<Buffer> {
  if (!hasPhotoSignature(content)) throw new ApiError('photo_type');
  let pixels: number;
  try {
    const { width, height } = await sharp(content, { limitInputPixels: false }).metadata();
    pixels = width * height;
  } catch {
    throw new ApiError('photo_type');
  }
  if (pixels > MAX_PIXELS) {
    throw new ApiError('photo_too_large', `The photo has more than ${MAX_PIXELS / 1e6} megapixels.`);
  }
  try {
    return await sharp(content, { limitInputPixels: MAX_PIXELS, failOn: 'error' })
      .rotate() // Applies the EXIF orientation before it is dropped.
      .resize({ width: MAX_SIDE, height: MAX_SIDE, fit: 'inside', withoutEnlargement: true })
      .webp({ quality: 80 })
      .timeout({ seconds: 15 })
      .toBuffer();
  } catch {
    throw new ApiError('photo_type');
  }
}

function hasPhotoSignature(content: Buffer): boolean {
  const jpeg = content.subarray(0, 3).equals(Buffer.from([0xff, 0xd8, 0xff]));
  const png = content.subarray(0, 8).equals(Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]));
  const webp = content.toString('latin1', 0, 4) === 'RIFF' && content.toString('latin1', 8, 12) === 'WEBP';
  return jpeg || png || webp;
}
