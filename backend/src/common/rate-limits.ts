import { applyDecorators, UseGuards } from '@nestjs/common';
import { SkipThrottle, Throttle, ThrottlerGuard, type ThrottlerModuleOptions } from '@nestjs/throttler';
import type { Request } from 'express';

const MINUTE = 60_000;
const HOUR = 60 * MINUTE;

export interface Limit {
  limit: number;
  ttl: number;
}

interface RouteLimits {
  /** Per network address. IPv6 addresses count per /64 network. */
  ip: Limit;
  /** Per signed-in user. */
  user?: Limit;
  /** Per value of one body field, such as a login challenge. */
  field?: Limit & { name: string };
}

/**
 * Nepali mobile networks put many phones behind one address. So a limit per
 * address is always high, and the narrow limits count something of one's own.
 * The limits per phone number and device are in the database.
 */
export const LIMITS = {
  health: { ip: { limit: 600, ttl: MINUTE } },
  requestCode: { ip: { limit: 300, ttl: HOUR } },
  verify: { ip: { limit: 1000, ttl: MINUTE }, field: { name: 'challengeId', limit: 10, ttl: MINUTE } },
  refresh: { ip: { limit: 1000, ttl: MINUTE }, field: { name: 'refreshToken', limit: 10, ttl: MINUTE } },
  uploadPhoto: { ip: { limit: 600, ttl: HOUR }, user: { limit: 60, ttl: HOUR } },
  viewPhoto: { ip: { limit: 6000, ttl: MINUTE } },
  report: { ip: { limit: 200, ttl: HOUR }, user: { limit: 20, ttl: HOUR } },
  event: { ip: { limit: 1000, ttl: MINUTE }, user: { limit: 120, ttl: MINUTE } },
  deviceToken: { ip: { limit: 1000, ttl: HOUR }, user: { limit: 30, ttl: HOUR } },
} satisfies Record<string, RouteLimits>;

/** All requests of one signed-in user together. The sign-in guard applies it. */
export const OVERALL_LIMIT: Limit = { limit: 300, ttl: MINUTE };

/** Signing out counts per session, apart from everything else. */
export const SIGN_OUT_LIMIT: Limit = { limit: 20, ttl: MINUTE };

/** The counters are kept in memory, under hashed keys. */
export const throttlerOptions: ThrottlerModuleOptions = {
  throttlers: [
    { name: 'ip', limit: 100, ttl: MINUTE },
    {
      name: 'user',
      limit: 100,
      ttl: MINUTE,
      // The sign-in guard has run before; without a user it has refused already.
      getTracker: (request) => request.signedIn.userId,
    },
    { name: 'field', limit: 100, ttl: MINUTE },
  ],
};

/** Put it on a route, not on a controller, or requests would count twice. */
export function RateLimit({ ip, user, field }: RouteLimits) {
  return applyDecorators(
    UseGuards(ThrottlerGuard),
    Throttle({
      ip,
      ...(user && { user }),
      ...(field && {
        field: { limit: field.limit, ttl: field.ttl, getTracker: (request) => bodyField(request as Request, field.name) },
      }),
    }),
    SkipThrottle({ user: !user, field: !field }),
  );
}

/** This runs before validation, so the field can be anything. */
function bodyField(request: Request, name: string): string {
  const value: unknown = request.body?.[name];
  return typeof value === 'string' ? value : `none:${request.ip}`;
}
