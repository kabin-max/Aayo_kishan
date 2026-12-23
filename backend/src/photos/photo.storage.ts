import { randomUUID } from 'node:crypto';
import { createReadStream } from 'node:fs';
import { mkdir, open, rename, rm, stat, writeFile } from 'node:fs/promises';
import { dirname, join } from 'node:path';
import type { Readable } from 'node:stream';
import type { AppConfig } from '../config/config.js';

export const PHOTO_STORAGE = Symbol('PhotoStorage');

/** Where photos live. A cloud bucket can replace the local disk behind this. */
export interface PhotoStorage {
  save(key: string, content: Buffer): Promise<void>;
  exists(key: string): Promise<boolean>;
  /** Null when there is no such photo. */
  read(key: string): Promise<Readable | null>;
  publicUrl(key: string): string;
}

const UUID = '[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}';

/** "<userId>/<uuid>.webp" or ".jpg", and nothing else. */
export const PHOTO_KEY = new RegExp(`^${UUID}/${UUID}\\.(?:webp|jpg)$`);

/** Turns "no such file" into a value, and nothing else. */
const ifMissing =
  <T>(value: T) =>
  (error: unknown): T => {
    if ((error as NodeJS.ErrnoException).code === 'ENOENT') return value;
    throw error;
  };

export class LocalPhotoStorage implements PhotoStorage {
  constructor(private readonly config: Pick<AppConfig, 'uploadDir' | 'publicBaseUrl'>) {}

  async save(key: string, content: Buffer): Promise<void> {
    const path = this.pathOf(key);
    if (!path) throw new Error('Invalid photo key');
    await mkdir(dirname(path), { recursive: true });
    // Rename at the end, so that nobody can read half a photo.
    const partial = `${path}.${randomUUID()}.part`;
    try {
      await writeFile(partial, content, { flag: 'wx' });
      await rename(partial, path);
    } catch (error) {
      await rm(partial, { force: true });
      throw error;
    }
  }

  async exists(key: string): Promise<boolean> {
    const path = this.pathOf(key);
    return path !== null && (await stat(path).then((entry) => entry.isFile(), ifMissing(false)));
  }

  async read(key: string): Promise<Readable | null> {
    const path = this.pathOf(key);
    if (!path) return null;
    try {
      // Opened here, so that a missing file is found before the answer starts.
      const file = await open(path, 'r');
      return createReadStream('', { fd: file });
    } catch (error) {
      return ifMissing(null)(error);
    }
  }

  publicUrl(key: string): string {
    return `${this.config.publicBaseUrl}/photos/${key}`;
  }

  /** The strict key pattern leaves no room for "..", drive letters or absolute paths. */
  private pathOf(key: string): string | null {
    return PHOTO_KEY.test(key) ? join(this.config.uploadDir, ...key.split('/')) : null;
  }
}
