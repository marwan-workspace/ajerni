import { spawn, spawnSync } from 'node:child_process';
import { generateKeyPairSync, randomBytes, randomUUID } from 'node:crypto';
import {
  copyFileSync,
  existsSync,
  mkdirSync,
  readFileSync,
  readdirSync,
  writeFileSync,
} from 'node:fs';
import { join } from 'node:path';
import { once } from 'node:events';
import { setTimeout as delay } from 'node:timers/promises';
import { fileURLToPath } from 'node:url';

const repository = fileURLToPath(new URL('../../', import.meta.url));
const backend = join(repository, 'backend');
// Another checkout can share the stack that is already running.
const project =
  process.env.AJERNI_LOCAL_PROJECT ??
  join(repository, '.ajerni-local-supabase');
const origin = 'http://127.0.0.1:54321';
const localConfig = join(project, 'supabase');
const jwtSecretFile = join(localConfig, 'jwt-secret');
const cliVersion = '3.5.0';

function requireDocker() {
  const result = spawnSync(
    'docker',
    ['version', '--format', '{{.Server.Version}}'],
    {
      stdio: 'ignore',
      timeout: 10_000,
      windowsHide: true,
    },
  );
  if (result.error?.code === 'ENOENT') {
    throw new Error(
      'Install Docker and add its executable to PATH before starting local Supabase.',
    );
  }
  if (result.status !== 0) {
    throw new Error(
      'Docker is not ready. Start the local Docker engine and verify docker version reports a Server section.',
    );
  }
}

function supabase(args, { quiet = false, cwd = project } = {}) {
  const env = Object.fromEntries(
    Object.entries(process.env).filter(([name]) => !/^supabase_/i.test(name)),
  );
  if (existsSync(jwtSecretFile)) {
    env.AJERNI_LOCAL_JWT_SECRET = readFileSync(jwtSecretFile, 'utf8');
  }
  const result = spawnSync('supabase', args, {
    cwd,
    env,
    encoding: 'utf8',
    maxBuffer: 16 * 1024 * 1024,
  });
  if (result.error?.code === 'ENOENT') {
    throw new Error(
      `Install Supabase CLI ${cliVersion} and add its executable to PATH.`,
    );
  }
  if (!quiet && result.stderr) process.stderr.write(result.stderr);
  if (result.status !== 0) {
    const error = new Error(
      `Supabase ${args[0]} failed (${result.status ?? result.error?.code}).`,
    );
    if (
      args[0] === 'start' &&
      /failed to bind host port 0\.0\.0\.0:5432[124]\/tcp: address already in use/.test(
        result.stderr ?? '',
      )
    ) {
      error.code = 'EADDRINUSE';
    }
    throw error;
  }
  return result.stdout;
}

function prepareProject() {
  const target = join(localConfig, 'migrations');
  mkdirSync(target, { recursive: true, mode: 0o700 });
  const source = join(repository, 'supabase');
  const migrations = readdirSync(join(source, 'migrations')).filter((name) =>
    /^\d+_.+\.sql$/.test(name),
  );
  const baseline = '202612070000_initial_schema.sql';
  const expected = new Map([
    [
      baseline,
      `set search_path = public, extensions;\n${readFileSync(join(source, 'schema.sql'), 'utf8')}\nreset search_path;\n`,
    ],
  ]);
  for (const name of migrations) {
    expected.set(name, readFileSync(join(source, 'migrations', name), 'utf8'));
  }
  for (const name of readdirSync(target)) {
    // Windows and Linux worktrees can materialize the same SQL with different EOLs.
    const stored = readFileSync(join(target, name), 'utf8');
    if (expected.get(name)?.replaceAll('\r\n', '\n') !== stored.replaceAll('\r\n', '\n')) {
      throw new Error(
        `The local migration snapshot differs at ${name}. Stop the stack, then move the ignored .ajerni-local-supabase folder aside before switching histories.`,
      );
    }
  }
  for (const [name, sql] of expected) {
    if (!existsSync(join(target, name)))
      writeFileSync(join(target, name), sql, { flag: 'wx' });
  }
  copyFileSync(
    join(source, 'local', 'config.toml'),
    join(localConfig, 'config.toml'),
  );
  const templates = join(localConfig, 'templates');
  mkdirSync(templates, { recursive: true });
  for (const template of ['confirm-email.html', 'recover-password.html']) {
    copyFileSync(
      join(source, 'local', 'templates', template),
      join(templates, template),
    );
  }
  if (!existsSync(jwtSecretFile)) {
    writeFileSync(jwtSecretFile, randomBytes(48).toString('hex'), {
      flag: 'wx',
      mode: 0o600,
    });
  }
  const keyFile = join(localConfig, 'signing_keys.json');
  if (!existsSync(keyFile)) {
    const { privateKey } = generateKeyPairSync('ec', {
      namedCurve: 'prime256v1',
    });
    const key = {
      ...privateKey.export({ format: 'jwk' }),
      alg: 'ES256',
      use: 'sig',
      key_ops: ['sign', 'verify'],
      ext: true,
      kid: randomUUID(),
    };
    writeFileSync(keyFile, JSON.stringify([key]), { flag: 'wx', mode: 0o600 });
  }
}

function configuration() {
  if (!existsSync(join(localConfig, 'config.toml'))) {
    throw new Error(
      'Prepare the disposable stack with node backend/scripts/local.mjs start first.',
    );
  }
  requireDocker();
  const status = Object.fromEntries(
    supabase(['status', '-o', 'env'], { quiet: true })
      .split(/\r?\n/)
      .map((line) => /^(\w+)="([^"\r\n]*)"$/.exec(line.trim()))
      .filter(Boolean)
      .map(([, name, value]) => [name, value]),
  );
  if (
    status.API_URL !== origin ||
    !status.ANON_KEY ||
    !status.SERVICE_ROLE_KEY
  ) {
    throw new Error(
      'The running Ajerni project did not report the expected local API address and keys.',
    );
  }
  return {
    NODE_ENV: 'development',
    AJERNI_LOCAL_SUPABASE: 'true',
    SUPABASE_URL: origin,
    SUPABASE_ANON_KEY: status.ANON_KEY,
    SUPABASE_SERVICE_ROLE_KEY: status.SERVICE_ROLE_KEY,
  };
}

function startApi(config, port) {
  const entry = join(backend, 'dist', 'main.js');
  if (!existsSync(entry))
    throw new Error('Run npm run build in backend first.');
  return spawn(process.execPath, [entry], {
    cwd: backend,
    stdio: 'inherit',
    env: {
      ...process.env,
      ...config,
      PORT: String(port),
      OBSERVE_APP_KEY: '',
      OBSERVE_APP_SECRET: '',
    },
  });
}

async function smoke({ withMobile }) {
  const config = configuration();
  if (!existsSync(join(backend, 'dist', 'main.js')))
    throw new Error('Run npm run build in backend first.');
  process.chdir(backend);
  Object.assign(process.env, config, {
    AJERNI_LOCAL_DEMO_SIGNING: 'true',
    AJERNI_LOCAL_DEMO_IDENTITY: 'true',
    AJERNI_LOCAL_DEMO_OWNERSHIP: 'true',
    OBSERVE_APP_KEY: '',
    OBSERVE_APP_SECRET: '',
  });
  const { verifyLocalServices } = await import('./verify-local.mjs');
  await verifyLocalServices(config, { withMobile });
}

try {
  switch (process.argv[2]) {
    case 'start': {
      if (supabase(['--version'], { cwd: repository }).trim() !== cliVersion)
        throw new Error(`Use Supabase CLI ${cliVersion}.`);
      requireDocker();
      prepareProject();
      try {
        supabase(['start']);
      } catch (error) {
        if (
          process.env.GITHUB_ACTIONS !== 'true' ||
          error.code !== 'EADDRINUSE'
        )
          throw error;
        // A hosted runner's outgoing connection can occupy a disposable port.
        // Allow one TCP timeout before retrying only the failed startup.
        console.warn('Local stack port busy. Retrying startup once in 65s.');
        await delay(65_000);
        supabase(['start']);
      }
      supabase(['migration', 'up']);
      configuration();
      console.log(`Ajerni local Supabase is running at ${origin}.`);
      break;
    }
    case 'seed': {
      const { seedFixtures } = await import('./seed-fixtures.mjs');
      await seedFixtures(configuration(), project);
      break;
    }
    case 'android-config': {
      const config = configuration();
      writeFileSync(
        join(project, 'android-demo.json'),
        JSON.stringify({
          AJERNI_DEMO_SIGNING: 'true',
          AJERNI_DEMO_IDENTITY: 'true',
          AJERNI_DEMO_OWNERSHIP: 'true',
          AJERNI_EMAIL_CODES_ENABLED: 'true',
          AJERNI_AUTH_URL: 'http://10.0.2.2:54321',
          AJERNI_API_BASE_URL: 'http://10.0.2.2:3000/api/v1',
          AJERNI_SUPABASE_PUBLIC_KEY: config.SUPABASE_ANON_KEY,
        }),
        { mode: 0o600 },
      );
      break;
    }
    case 'api': {
      const config = {
        ...configuration(),
        AJERNI_LOCAL_DEMO_SIGNING: String(
          process.argv.includes('--with-demo-signing'),
        ),
        AJERNI_LOCAL_DEMO_IDENTITY: String(
          process.argv.includes('--with-demo-identity'),
        ),
        AJERNI_LOCAL_DEMO_OWNERSHIP: String(
          process.argv.includes('--with-demo-ownership'),
        ),
      };
      const port = Number(process.env.AJERNI_LOCAL_API_PORT ?? 3000);
      if (!Number.isInteger(port) || port < 1024 || port > 65535)
        throw new Error('Invalid local API port');
      const [code] = await once(startApi(config, port), 'exit');
      process.exitCode = code ?? 1;
      break;
    }
    case 'smoke':
      await smoke({ withMobile: process.argv.includes('--with-mobile') });
      break;
    case 'reminders': {
      const config = configuration();
      const { createClient } = await import('@supabase/supabase-js');
      const client = createClient(
        config.SUPABASE_URL,
        config.SUPABASE_SERVICE_ROLE_KEY,
        {
          auth: { persistSession: false, autoRefreshToken: false },
        },
      );
      const { data, error } = await client.rpc('dispatch_viewing_reminders');
      if (error) throw new Error('Local viewing reminder dispatch failed.');
      console.log(`Created ${data} in-app viewing reminders.`);
      const lease = await client.rpc('dispatch_lease_expiry_reminders');
      if (lease.error) throw new Error('Local lease expiry dispatch failed.');
      console.log(`Created ${lease.data} in-app lease expiry reminders.`);
      break;
    }
    case 'stop':
      if (existsSync(localConfig)) supabase(['stop']);
      break;
    default:
      throw new Error(
        'Usage: node backend/scripts/local.mjs <start|seed|android-config|api [--with-demo-signing] [--with-demo-identity] [--with-demo-ownership]|smoke [--with-mobile]|reminders|stop>',
      );
  }
} catch (error) {
  if (error.code === 'ERR_ASSERTION' || error.name === 'TimeoutError') {
    console.error(error.stack?.split('\n').filter(line => line.includes('verify-local.mjs:')).join('\n'));
  }
  console.error(error.message);
  process.exitCode = 1;
}
