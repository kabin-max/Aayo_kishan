import sharp from 'sharp';

export function plainPhoto(format: 'jpeg' | 'png' | 'webp', width: number, height: number): Promise<Buffer> {
  return sharp({ create: { width, height, channels: 3, background: '#c33' } }).toFormat(format).toBuffer();
}

/** 60 x 40, marked as turned by 90 degrees, with a GPS position. */
export async function photoWithGps(): Promise<Buffer> {
  return sharp(await plainPhoto('jpeg', 60, 40))
    .withMetadata({ orientation: 6 })
    .withExifMerge({
      IFD0: { Make: 'SecretCamera' },
      IFD3: { GPSLatitudeRef: 'N', GPSLatitude: '27/1 41/1 30/1', GPSLongitudeRef: 'E', GPSLongitude: '85/1 19/1 0/1' },
    })
    .jpeg()
    .toBuffer();
}
