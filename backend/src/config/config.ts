import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';

export interface FirebaseAccount {
  projectId: string;
  clientEmail: string;
  privateKey: string;
}

/** Every setting of the server. Built once, at start, by `loadConfig`. */
export class AppConfig {
  production!: boolean;
  port!: number;
  publicBaseUrl!: string;
  trustProxyHops!: number;
  databaseUrl!: string;
  databasePoolSize!: number;
  accessTokenSecret!: string;
  otpSecret!: string;
  otpTestCode!: string | null;
  smsProvider!: 'development';
  uploadDir!: string;
  expiryJobSeconds!: number;
  firebase!: FirebaseAccount | null;
}

/** A setting is wrong. The message is safe to log: it never holds a value. */
export class SettingsError extends Error {}

type Env = Record<string, string | undefined>;

const PLACEHOLDER = /change|replace|example|secret|password/i;

/**
 * Reads and checks the environment. Throws one error listing every problem,
 * naming settings but never their values.
 */
export function loadConfig(env: Env = process.env): AppConfig {
  const problems: string[] = [];
  const config = new AppConfig();

  // An unset NODE_ENV counts as production, so forgetting it is safe.
  const mode = env.NODE_ENV || 'production';
  if (!['production', 'development', 'test'].includes(mode)) {
    problems.push('NODE_ENV must be production, development or test');
  }
  const production = mode !== 'development' && mode !== 'test';
  config.production = production;

  const integer = (name: string, fallback: number, min: number, max: number) => {
    const raw = env[name];
    if (!raw) return fallback;
    const value = Number(raw);
    if (!Number.isInteger(value) || value < min || value > max) {
      problems.push(`${name} must be a whole number from ${min} to ${max}`);
    }
    return value;
  };

  const secret = (name: string) => {
    const value = env[name] ?? '';
    if (value.length < 32) {
      problems.push(`${name} must have at least 32 characters`);
    } else if (production && (PLACEHOLDER.test(value) || new Set(value).size < 12)) {
      problems.push(`${name} looks like a placeholder; generate a random one`);
    }
    return value;
  };

  config.port = integer('PORT', 3000, 0, 65535);
  config.trustProxyHops = integer('TRUST_PROXY_HOPS', 0, 0, 10);
  config.databasePoolSize = integer('DATABASE_POOL_SIZE', 10, 1, 100);
  config.expiryJobSeconds = integer('EXPIRY_JOB_SECONDS', 180, 1, 3600);
  config.uploadDir = resolve(env.UPLOAD_DIR || 'uploads');

  config.publicBaseUrl = (env.PUBLIC_BASE_URL || `http://localhost:${config.port}`).replace(/\/+$/, '');
  if (!/^https?:\/\/[^\s?#]+$/.test(config.publicBaseUrl)) {
    problems.push('PUBLIC_BASE_URL must be an http or https address');
  } else if (production && !config.publicBaseUrl.startsWith('https://')) {
    problems.push('PUBLIC_BASE_URL must use https in production');
  }

  config.databaseUrl = env.DATABASE_URL ?? '';
  if (!/^postgres(ql)?:\/\//.test(config.databaseUrl)) {
    problems.push('DATABASE_URL must be a postgresql:// address');
  }

  config.accessTokenSecret = secret('ACCESS_TOKEN_SECRET');
  config.otpSecret = secret('OTP_SECRET');
  if (config.accessTokenSecret && config.accessTokenSecret === config.otpSecret) {
    problems.push('ACCESS_TOKEN_SECRET and OTP_SECRET must differ');
  }

  config.otpTestCode = env.OTP_TEST_CODE || null;
  if (config.otpTestCode && production) {
    problems.push('OTP_TEST_CODE is not allowed in production');
  } else if (config.otpTestCode && !/^\d{6}$/.test(config.otpTestCode)) {
    problems.push('OTP_TEST_CODE must be 6 digits');
  }

  config.smsProvider = 'development';
  if ((env.SMS_PROVIDER || 'development') !== 'development') {
    problems.push('SMS_PROVIDER is unknown; only "development" exists so far');
  } else if (production) {
    problems.push('SMS_PROVIDER "development" sends no messages and is not allowed in production');
  }

  config.firebase = readFirebase(env, problems);

  if (problems.length > 0) {
    throw new SettingsError(`Invalid settings:\n- ${problems.join('\n- ')}`);
  }
  return config;
}

function readFirebase(env: Env, problems: string[]): FirebaseAccount | null {
  const provider = env.PUSH_PROVIDER || 'none';
  if (provider === 'none') return null;
  if (provider !== 'firebase') {
    problems.push('PUSH_PROVIDER must be none or firebase');
    return null;
  }
  try {
    const file = JSON.parse(readFileSync(env.FIREBASE_SERVICE_ACCOUNT_FILE ?? '', 'utf8'));
    const account = {
      projectId: file.project_id,
      clientEmail: file.client_email,
      privateKey: file.private_key,
    };
    if (Object.values(account).every((value) => typeof value === 'string' && value)) return account;
  } catch {
    // Reported below, without the file's content.
  }
  problems.push('FIREBASE_SERVICE_ACCOUNT_FILE must point to a Firebase service account file');
  return null;
}
