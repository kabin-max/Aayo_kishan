import { IsInt, IsOptional, IsString, Max, MaxLength, Min } from 'class-validator';
import { ApiError } from './errors.js';
import { QueryNumber } from './numbers.js';

export class PageQuery {
  @IsOptional()
  @IsString()
  @MaxLength(200)
  cursor?: string;

  @IsOptional()
  @QueryNumber()
  @IsInt()
  @Min(1)
  @Max(50)
  limit: number = 20;
}

export interface Page<T> {
  items: T[];
  nextCursor: string | null;
}

/** The last row already seen. */
export interface Position {
  at: string | null;
  id: string | null;
}

const UUID = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/;
const TIME = /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d{1,6})?Z$/;

export function readCursor(cursor: string | undefined): Position {
  if (cursor === undefined) return { at: null, id: null };
  const [at = '', id = '', ...rest] = Buffer.from(cursor, 'base64url').toString('utf8').split('|');
  if (rest.length > 0 || !TIME.test(at) || Number.isNaN(Date.parse(at)) || !UUID.test(id)) {
    throw new ApiError('validation_failed', 'cursor is not valid');
  }
  return { at, id };
}

/** How many rows to ask for: one extra tells whether another page exists. */
export const rowsToFetch = (page: PageQuery): number => page.limit + 1;

export function toPage<R extends { id: string; created_at: string }, T>(
  rows: R[],
  limit: number,
  map: (row: R) => T,
): Page<T> {
  const shown = rows.slice(0, limit);
  const last = shown.at(-1);
  const nextCursor =
    last && rows.length > limit
      ? Buffer.from(`${last.created_at}|${last.id}`).toString('base64url')
      : null;
  return { items: shown.map(map), nextCursor };
}
