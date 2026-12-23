import { spawnSync } from 'node:child_process';
import { closeSync, openSync, readdirSync } from 'node:fs';
import { basename, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const tests = fileURLToPath(new URL('./', import.meta.url));
const migrations = fileURLToPath(new URL('../migrations/', import.meta.url));
const connection = process.argv.slice(2);

function psqlCommand([mode, target, fixture, ...extra]) {
  if (
    !extra.length &&
    mode === '--docker' &&
    /^[a-f0-9]{12,64}$/.test(target) &&
    !fixture
  ) {
    return ['docker', ['exec', '-i', target, 'psql', '-U', 'postgres']];
  }
  if (
    !extra.length &&
    mode === '--psql' &&
    target &&
    /^postgresql:\/\/fixture_admin@127\.0\.0\.1:\d{4,5}\/postgres$/.test(
      fixture,
    )
  ) {
    return [target, ['-d', fixture]];
  }
  throw new Error(
    'Supply the disposable PostgreSQL container ID or the loopback fixture database.',
  );
}

function sqlFiles(directory, pattern) {
  return readdirSync(directory, { withFileTypes: true })
    .filter((entry) => entry.isFile() && pattern.test(entry.name))
    .map((entry) => entry.name)
    .sort()
    .map((name) => join(directory, name));
}

function run(command, args, input = 'inherit') {
  const result = spawnSync(command, args, {
    stdio: [input, input === 'inherit' ? 'inherit' : 'pipe', 'inherit'],
    encoding: 'utf8',
    windowsHide: true,
    env: { ...process.env, PGCLIENTENCODING: 'UTF8' },
  });
  if (result.error || result.status !== 0) {
    if (result.stdout) process.stderr.write(result.stdout);
    throw new Error(
      `${command} failed: ${result.error?.message ?? result.signal ?? `exit ${result.status}`}`,
    );
  }
}

try {
  const [command, args] = psqlCommand(connection);
  const files = [
    join(tests, 'fixture-auth.sql'),
    join(tests, 'fixture-storage.sql'),
    join(tests, '../schema.sql'),
    ...sqlFiles(migrations, /\.sql$/).flatMap((file) => {
      const version = basename(file).slice(9, 12);
      if (!['057', '069'].includes(version)) return [file];
      return [
        join(tests, `upgrade-${version}-seed.sql`),
        file,
        join(tests, `upgrade-${version}-verify.sql`),
      ];
    }),
    ...sqlFiles(tests, /^g.*-.*\.sql$/),
  ];
  for (const file of files) {
    console.log(`Applying ${basename(file)}`);
    const input = openSync(file, 'r');
    try {
      run(command, [...args, '-Xq', '-v', 'ON_ERROR_STOP=1'], input);
    } finally {
      closeSync(input);
    }
  }
  run(process.execPath, [join(tests, 'verify-state-races.cjs'), ...connection]);
  console.log('Migration replay and PostgreSQL fixture suites passed.');
} catch (error) {
  console.error(error.message);
  process.exitCode = 1;
}
