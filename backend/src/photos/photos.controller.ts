import { randomUUID } from 'node:crypto';
import { extname } from 'node:path';
import {
  Controller,
  Get,
  Inject,
  Param,
  Post,
  Res,
  StreamableFile,
  UploadedFile,
  UseGuards,
  UseInterceptors,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import type { Response } from 'express';
import type { SignedIn } from '../auth/access-tokens.js';
import { Me, Public } from '../auth/auth.guard.js';
import { ApiError } from '../common/errors.js';
import { LIMITS, RateLimit } from '../common/rate-limits.js';
import { Database } from '../database/database.js';
import { FarmerGuard } from './farmer.guard.js';
import { processPhoto } from './photo.processor.js';
import { PHOTO_KEY, PHOTO_STORAGE, type PhotoStorage } from './photo.storage.js';

const MAX_BYTES = 2 * 1024 * 1024;

@Controller()
export class PhotosController {
  constructor(
    @Inject(PHOTO_STORAGE) private readonly storage: PhotoStorage,
    private readonly farmers: FarmerGuard,
    private readonly db: Database,
  ) {}

  /** The upload stops as soon as it passes the limit; the guards run before it is read. */
  @Post('v1/photos')
  @RateLimit(LIMITS.uploadPhoto)
  @UseGuards(FarmerGuard)
  @UseInterceptors(FileInterceptor('file', { limits: { fileSize: MAX_BYTES, files: 1, fields: 0 } }))
  async upload(@Me() me: SignedIn, @UploadedFile() file?: Express.Multer.File) {
    if (!file) throw new ApiError('validation_failed', 'Send the photo as multipart field "file"');
    const photo = await processPhoto(file.buffer);
    // Again: a slow upload leaves time to be suspended.
    await this.farmers.check(me.userId);
    const photoKey = `${me.userId}/${randomUUID()}.webp`;
    await this.storage.save(photoKey, photo);
    return { photoKey, photoUrl: this.storage.publicUrl(photoKey) };
  }

  /**
   * Open without signing in, like a photo on a public file server: the random
   * name cannot be guessed, and image widgets send no token. The cache time is
   * short, so that a hidden photo also disappears from phones and proxies.
   */
  @Public()
  @RateLimit(LIMITS.viewPhoto)
  @Get('photos/:userId/:name')
  async download(
    @Param('userId') userId: string,
    @Param('name') name: string,
    @Res({ passthrough: true }) response: Response,
  ): Promise<StreamableFile> {
    const key = `${userId}/${name}`;
    const photo = PHOTO_KEY.test(key) && (await this.isVisible(key)) ? await this.storage.read(key) : null;
    if (!photo) throw new ApiError('not_found');
    response.setHeader('Cache-Control', 'public, max-age=3600');
    return new StreamableFile(photo, { type: extname(name) === '.jpg' ? 'image/jpeg' : 'image/webp' });
  }

  private async isVisible(key: string): Promise<boolean> {
    const [row] = await this.db.asNobody((tx) =>
      tx.query<{ visible: boolean }>('select app.photo_visible($1) as visible', [key]),
    );
    return row?.visible === true;
  }
}
