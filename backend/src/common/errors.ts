/** Every error code of the API contract, with its HTTP status. */
export const ERROR_STATUS = {
  validation_failed: 400,
  unauthenticated: 401,
  invalid_code: 401,
  invalid_refresh_token: 401,
  forbidden: 403,
  suspended: 403,
  wrong_role: 403,
  profile_required: 403,
  not_found: 404,
  profile_exists: 409,
  duplicate_request: 409,
  invalid_status: 409,
  order_expired: 409,
  insufficient_stock: 409,
  listing_unavailable: 409,
  already_reviewed: 409,
  photo_too_large: 413,
  photo_type: 415,
  otp_rate_limited: 429,
  rate_limited: 429,
  internal: 500,
} as const;

export type ErrorCode = keyof typeof ERROR_STATUS;

const MESSAGES: Record<ErrorCode, string> = {
  validation_failed: 'The request is not valid.',
  unauthenticated: 'Sign in first.',
  invalid_code: 'The code is wrong, used or expired.',
  invalid_refresh_token: 'The refresh token is not valid. Sign in again.',
  forbidden: 'You are not allowed to do this.',
  suspended: 'This account is suspended.',
  wrong_role: 'This action needs the other role.',
  profile_required: 'Create a profile first.',
  not_found: 'Not found.',
  profile_exists: 'This account already has a profile.',
  duplicate_request: 'You already have an open request for this listing.',
  invalid_status: 'The current status does not allow this action.',
  order_expired: 'The request was not answered in time.',
  insufficient_stock: 'Not enough quantity is left.',
  listing_unavailable: 'The listing is no longer available.',
  already_reviewed: 'This order already has a review.',
  photo_too_large: 'The photo is too large.',
  photo_type: 'The file is not a readable JPEG, PNG or WebP photo.',
  otp_rate_limited: 'Too many codes requested. Try again later.',
  rate_limited: 'Too many requests. Try again later.',
  internal: 'Something went wrong.',
};

export class ApiError extends Error {
  readonly status: number;

  constructor(
    readonly code: ErrorCode,
    message: string = MESSAGES[code],
  ) {
    super(message);
    this.status = ERROR_STATUS[code];
  }
}

export function isErrorCode(value: unknown): value is ErrorCode {
  return typeof value === 'string' && Object.hasOwn(ERROR_STATUS, value);
}
