import { Transform } from 'class-transformer';
import { ValidateBy } from 'class-validator';

/** Works on the number itself: 1e-7 has no decimal point when written as text. */
export function isAmount(value: unknown): boolean {
  return (
    typeof value === 'number' &&
    value > 0 &&
    value <= 100_000 &&
    Math.round(value * 100) / 100 === value
  );
}

/** Kilograms or rupees. */
export function Amount() {
  return ValidateBy({
    name: 'amount',
    validator: {
      validate: isAmount,
      defaultMessage: () => '$property must be above 0, at most 100000, with at most two decimals',
    },
  });
}

/** A number in a query. Anything but plain digits, such as "" or "1e2", becomes NaN and is refused. */
export function QueryNumber() {
  return Transform(({ value }) =>
    typeof value === 'string' && /^-?\d{1,6}(\.\d{1,20})?$/.test(value) ? Number(value) : Number.NaN,
  );
}
