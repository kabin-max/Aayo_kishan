import { Logger } from '@nestjs/common';
import { createApp } from './app.js';
import { describeError } from './common/error.filter.js';
import { loadConfig, SettingsError } from './config/config.js';

const logger = new Logger('Kisan');

// A request that never ends must not block a restart for ever.
for (const signal of ['SIGTERM', 'SIGINT'] as const) {
  process.once(signal, () => setTimeout(() => process.exit(1), 25_000).unref());
}

try {
  const config = loadConfig();
  const app = await createApp(config);
  await app.listen(config.port);
  logger.log(`Listening on port ${config.port}`);
} catch (error) {
  logger.fatal(error instanceof SettingsError ? error.message : `Could not start: ${describeError(error)}`);
  process.exit(1);
}
