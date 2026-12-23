import { applyDecorators, type ValidationError, ValidationPipe } from '@nestjs/common';
import { Transform } from 'class-transformer';
import { IsString, Length, Matches, ValidateIf } from 'class-validator';
import { ApiError } from './errors.js';

/** Checks every body, query and id, and rejects fields that are not declared. */
export function createValidationPipe(): ValidationPipe {
  return new ValidationPipe({
    transform: true,
    whitelist: true,
    forbidNonWhitelisted: true,
    forbidUnknownValues: true,
    stopAtFirstError: true,
    exceptionFactory: (errors) => new ApiError('validation_failed', summarise(errors)),
  });
}

function summarise(errors: ValidationError[]): string {
  const messages = errors.flatMap((error) => Object.values(error.constraints ?? {}));
  return messages.slice(0, 5).join('; ').slice(0, 500) || 'The request is not valid.';
}

const trimmed = Transform(({ value }) => (typeof value === 'string' ? value.trim() : value));

/** Like IsOptional, but null is still an error. */
export const IfSent = () => ValidateIf((_, value) => value !== undefined);

/** A trimmed, single-line text without control characters. */
export function ShortText(max: number) {
  return applyDecorators(
    trimmed,
    IsString(),
    Length(1, max),
    Matches(/^\P{Cc}*$/u, { message: '$property contains control characters' }),
  );
}

/** A trimmed text that may have line breaks. */
export function LongText(min: number, max: number) {
  return applyDecorators(
    trimmed,
    IsString(),
    Length(min, max),
    Matches(/^[\P{Cc}\n\r\t]*$/u, { message: '$property contains control characters' }),
  );
}
