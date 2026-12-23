import { Param, ParseUUIDPipe } from '@nestjs/common';
import { ApiError } from './errors.js';

/** The `:id` of the path, which must be a UUID. */
export const IdParam = () =>
  Param('id', new ParseUUIDPipe({ exceptionFactory: () => new ApiError('validation_failed', 'id must be a UUID') }));
