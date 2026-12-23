// One server, one database per test file, all files at the same time.
import { spawn } from 'node:child_process';
import { readdir } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { startDatabase } from './start.mjs';

const folder = fileURLToPath(new URL('../tests/', import.meta.url));
const files = (await readdir(folder)).filter((name) => name.endsWith('.test.mjs')).sort();
const db = await startDatabase({ port: Number(process.env.KISAN_TEST_PORT ?? 5544) });
try {
  const databases = {};
  for (const file of files) databases[file] = await db.createDatabase(`test_${file.split('.')[0]}`);
  process.exitCode = await new Promise((resolve) => {
    spawn(process.execPath, ['--test', '--test-timeout=30000', ...files.map((file) => `${folder}${file}`)], {
      stdio: 'inherit',
      env: { ...process.env, KISAN_TEST_DATABASES: JSON.stringify(databases), KISAN_API_PASSWORD: db.apiPassword },
    }).on('close', (code) => resolve(code ?? 1));
  });
} finally {
  await db.stop();
}
