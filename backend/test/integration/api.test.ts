import { after, before, describe } from 'node:test';
import { type Api, startApi, startDatabase, type TestDatabase } from '../helpers/api.js';
import { authTests } from './auth.js';
import { flowTests } from './flow.js';
import { limitTests } from './limits.js';
import { photoTests } from './photos.js';
import { ruleTests } from './rules.js';

export interface Context {
  api: Api;
  db: TestDatabase;
}

/** One database and one server; every test uses its own people, so they run together. */
describe('API on a real PostgreSQL', { concurrency: 8 }, () => {
  const context = {} as Context;

  before(async () => {
    context.db = await startDatabase();
    context.api = await startApi(context.db);
  });
  after(async () => {
    await context.api?.stop();
    await context.db?.stop();
  });

  authTests(context);
  flowTests(context);
  photoTests(context);
  ruleTests(context);
  limitTests(context);
});
