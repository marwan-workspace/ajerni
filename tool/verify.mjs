import { spawnSync } from 'node:child_process';
import { join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('../', import.meta.url));
const backend = join(root, 'backend');
const isWindows = process.platform === 'win32';
const args = process.argv.slice(2);
const install = args.includes('--install');
const groups = args.filter((arg) => arg !== '--install');

function run(command, args, { cwd = root, useShell = false, env = {} } = {}) {
  // Only npm and Flutter's fixed commands use the shell for Windows batch shims.
  const throughShell = isWindows && useShell;
  const result = spawnSync(
    throughShell ? [command, ...args].join(' ') : command,
    throughShell ? [] : args,
    {
      cwd,
      shell: throughShell,
      stdio: 'inherit',
      windowsHide: true,
      env: { ...process.env, ...env, CI: 'true' },
    },
  );
  if (result.error || result.status !== 0) {
    throw new Error(
      `${command} ${args.join(' ')}: ${result.error?.message ?? result.signal ?? `exit ${result.status}`}`,
    );
  }
}

function npm(...args) {
  run('npm', args, { cwd: backend, useShell: true });
}

function flutter(...args) {
  // These checks target mobile. Avoid desktop plugin regeneration and symlinks.
  run('flutter', args, {
    useShell: true,
    env: {
      FLUTTER_LINUX: 'false',
      FLUTTER_MACOS: 'false',
      FLUTTER_WINDOWS: 'false',
    },
  });
}

function verifyBackend() {
  npm('run', 'lint');
  run(process.execPath, [
    '--test',
    'backend/scripts/inbox-delivery.test.mjs',
    'backend/scripts/private-list.test.mjs',
    'backend/scripts/gp1-ai/photo-similarity.test.mjs',
  ]);
  npm('test', '--', '--runInBand');
  npm('run', 'test:e2e', '--', '--runInBand');
  run('git', ['ls-files', '--error-unmatch', 'docs/api/openapi.json']);
  npm('run', 'openapi:check');
  run(process.execPath, ['backend/scripts/evaluate-rental-scope.mjs']);
  run(process.execPath, ['backend/scripts/evaluate-photo-signals.mjs']);
  run(process.execPath, ['docs/api/inventory.mjs', '--check']);
}

function verifyMobile() {
  // The Windows short path for the local SDK can otherwise be analyzed as app source.
  flutter('analyze', '--no-pub', '--no-fatal-infos', 'lib', 'test', 'tool');
  flutter('test', '--no-pub');
}

function verifyAndroid() {
  // Dart pub get alone does not generate the native plugin registrant.
  if (!install) flutter('pub', 'get', '--offline', '--enforce-lockfile');
  flutter('build', 'apk', '--debug', '--no-pub');
}

function verifyDatabase() {
  const container = process.env.AJERNI_POSTGRES_CONTAINER;
  if (container) {
    run(process.execPath, [
      'supabase/tests/verify-fixtures.mjs',
      '--docker',
      container,
    ]);
    return;
  }

  const bin = process.env.AJERNI_POSTGRES_BIN;
  if (!bin) {
    throw new Error(
      'Set AJERNI_POSTGRES_BIN to the local PostgreSQL bin directory, or use the disposable CI PostgreSQL service.',
    );
  }
  run(isWindows ? 'powershell.exe' : 'pwsh', [
    '-NoProfile',
    '-File',
    'supabase/tests/Test-LocalMigrations.ps1',
    '-PostgresBin',
    bin,
  ]);
}

function simulatedAndroid() {
  const project = resolve(root, process.env.AJERNI_LOCAL_PROJECT || '.ajerni-local-supabase');
  const config = join(project, 'android-demo.json');
  // The Windows Flutter batch shim receives a single command string.
  if (isWindows && /["%&|<>^!\r\n]/.test(config)) throw new Error('Unsafe Android configuration path');
  run(process.execPath, ['backend/scripts/local.mjs', 'android-config']);
  if (!install) flutter('pub', 'get', '--offline', '--enforce-lockfile');
  flutter(
    'build',
    'apk',
    '--profile',
    '--no-pub',
    '--dart-define-from-file=' + (isWindows ? '"' + config + '"' : config),
  );
}

const checks = new Map([
  ['demo-android', simulatedAndroid],
  [
    'ai',
    () =>
      run(process.execPath, [
        '--test',
        'backend/scripts/gp1-ai/legal-copilot-fixture.test.mjs',
        'backend/scripts/gp1-ai/rent-valuation-fixture.test.mjs',
        'backend/scripts/gp1-ai/score-referrals.test.mjs',
      ]),
  ],
  ['backend', verifyBackend],
  ['mobile', verifyMobile],
  ['database', verifyDatabase],
  ['android', verifyAndroid],
  [
    'integration',
    () =>
      run(process.execPath, [
        'backend/scripts/local.mjs',
        'smoke',
        '--with-mobile',
      ]),
  ],
]);

if (args.length === 1 && args[0] === '--help') {
  console.log(
    'Usage: node tool/verify.mjs [backend] [mobile] [database] [android] [integration] [demo-android] [ai] [--install]',
  );
  console.log(
    'Default: backend, mobile, database. Integration uses an already running disposable stack.',
  );
  process.exit(0);
}
if (groups.some((group) => !checks.has(group))) {
  console.error('Unknown check. Use node tool/verify.mjs --help.');
  process.exit(2);
}

const selected = groups.length
  ? [...new Set(groups)]
  : ['backend', 'mobile', 'database'];
const git = (args) =>
  spawnSync('git', args, {
    cwd: root,
    encoding: 'utf8',
    windowsHide: true,
  });
const commit = git(['rev-parse', 'HEAD']);
const status = git(['status', '--porcelain']);
if (commit.status === 0 && status.status === 0) {
  console.log(
    `Ajerni revision: ${commit.stdout.trim()} (${status.stdout.trim() ? 'working tree has changes' : 'clean working tree'})`,
  );
}
const results = new Map();
const failedSetup = new Set();
for (const [neededBy, setup] of [
  [['backend', 'integration'], () => npm('ci')],
  [
    ['mobile', 'android', 'integration', 'demo-android'],
    () => flutter('pub', 'get', '--enforce-lockfile'),
  ],
]) {
  if (install && neededBy.some((group) => selected.includes(group))) {
    try {
      setup();
    } catch (error) {
      console.error(error.message);
      for (const group of neededBy) failedSetup.add(group);
    }
  }
}
for (const name of selected) {
  const started = performance.now();
  console.log(`\n=== ${name} ===`);
  try {
    if (failedSetup.has(name)) throw new Error('Dependency setup failed');
    checks.get(name)();
    results.set(name, 'PASS');
  } catch (error) {
    console.error(error.message);
    results.set(name, 'FAIL');
  }
  console.log(
    `${name}: ${results.get(name)} (${((performance.now() - started) / 1000).toFixed(1)}s)`,
  );
}
console.log(
  '\nAjerni checks: ' +
    [...results].map(([name, result]) => `${name} ${result}`).join(', '),
);
process.exitCode = [...results.values()].includes('FAIL') ? 1 : 0;
