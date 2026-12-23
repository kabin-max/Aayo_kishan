import { type ArgumentsHost, Catch, type ExceptionFilter, HttpException, Logger } from '@nestjs/common';
import type { Request, Response } from 'express';
import { DatabaseError } from 'pg';
import { ApiError, type ErrorCode, isErrorCode } from './errors.js';

/** Turns every error into the one format of the contract. */
@Catch()
export class ErrorFilter implements ExceptionFilter {
  private readonly logger = new Logger('Errors');

  catch(exception: unknown, host: ArgumentsHost): void {
    const http = host.switchToHttp();
    const request = http.getRequest<Request>();
    const response = http.getResponse<Response>();
    const error = toApiError(exception);

    if (error.code === 'internal') {
      this.logger.error(`${request.method} ${routeOf(request)}: ${describeError(exception)}`);
    }
    if (response.headersSent) {
      response.destroy();
      return;
    }
    response.status(error.status).json({ error: { code: error.code, message: error.message } });
  }
}

export function toApiError(exception: unknown): ApiError {
  if (exception instanceof ApiError) return exception;
  if (exception instanceof DatabaseError) return fromDatabase(exception);
  const cause = (exception as { cause?: { code?: string } } | null)?.cause;
  if (cause?.code === 'LIMIT_FILE_SIZE') return new ApiError('photo_too_large');

  const status =
    exception instanceof HttpException
      ? exception.getStatus()
      : ((exception as { status?: unknown } | null)?.status ?? 500);
  return new ApiError(codeForStatus(Number(status)));
}

function codeForStatus(status: number): ErrorCode {
  if (status === 401) return 'unauthenticated';
  if (status === 403) return 'forbidden';
  if (status === 404) return 'not_found';
  if (status === 429) return 'rate_limited';
  // Malformed JSON, a body over the limit, a wrong content type and so on.
  if (status >= 400 && status < 500) return 'validation_failed';
  return 'internal';
}

function fromDatabase(error: DatabaseError): ApiError {
  if (error.code === 'P0001' && isErrorCode(error.message)) return new ApiError(error.message);
  // Row-level security or a missing grant refused the statement.
  if (error.code === '42501') return new ApiError('forbidden');
  // Bad values (class 22), too large ones (54000), and broken foreign key, check or not-null rules.
  if (error.code?.startsWith('22') || ['23503', '23514', '23502', '54000'].includes(error.code ?? '')) {
    return new ApiError('validation_failed');
  }
  return new ApiError('internal');
}

/** The route pattern, never the address: a query string can hold a location. */
function routeOf(request: Request): string {
  return (request as { route?: { path?: string } }).route?.path ?? '(no route)';
}

/**
 * Describes an error for the log without its message, because database and
 * network messages can quote phone numbers or request values.
 */
export function describeError(error: unknown): string {
  if (!(error instanceof Error)) return 'unknown error';
  const { code, constraint, routine } = error as DatabaseError;
  const details = [code, constraint, routine].filter(Boolean).join(' ');
  const frames = (error.stack ?? '').split('\n').filter((line) => /^\s+at /.test(line));
  return [`${error.name} ${details}`.trim(), ...frames.slice(0, 8)].join('\n');
}
