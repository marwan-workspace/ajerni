// Representative concurrent load, latency, connection-pool, and lock-wait
// measurement against the disposable local API + PostgreSQL 18 stack.
// Scope: 500 total requests across two waves (10 and 25 max concurrent workers).
// Sustained-load acceptance remains pending separate long-duration testing.
import { execFile } from 'node:child_process';
import { cpus } from 'node:os';
import { promisify } from 'node:util';

const execFileAsync = promisify(execFile);
const base =
  (process.env.AJERNI_API_URL ?? 'http://127.0.0.1:3000/api/v1').replace(
    /\/+$/,
    '',
  ) + '/';
const sampleListingId = '00dd7600-4452-4000-8000-000000000001';
const routes = [
  'health',
  'properties?limit=20',
  'properties?purpose=rent&city=Amman&maxPriceJod=350',
  `properties/${sampleListingId}`,
];

async function queryPgStats() {
  try {
    const sql = `
      SELECT json_build_object(
        'max_connections', current_setting('max_connections')::int,
        'total_connections', (SELECT count(*) FROM pg_stat_activity),
        'active_connections', (SELECT count(*) FROM pg_stat_activity WHERE state = 'active'),
        'idle_connections', (SELECT count(*) FROM pg_stat_activity WHERE state = 'idle'),
        'waiting_locks', (SELECT count(*) FROM pg_locks WHERE NOT granted),
        'deadlocks', (SELECT coalesce(sum(deadlocks), 0) FROM pg_stat_database WHERE datname = current_database())
      )::text;
    `;
    const { stdout } = await execFileAsync(
      'docker',
      [
        'exec',
        'supabase_db_ajerni-local',
        'psql',
        '-U',
        'postgres',
        '-tA',
        '-c',
        sql,
      ],
      { encoding: 'utf8', timeout: 5000 },
    );
    return JSON.parse(stdout.trim());
  } catch (err) {
    return { error: String(err.message ?? err) };
  }
}

async function runWave(concurrency, totalRequests) {
  const durations = [];
  let errors = 0;
  let next = 0;
  const started = performance.now();

  async function worker() {
    while (true) {
      const idx = next++;
      if (idx >= totalRequests) return;
      const path = routes[idx % routes.length];
      const t0 = performance.now();
      try {
        const res = await fetch(base + path, {
          redirect: 'error',
          signal: AbortSignal.timeout(8000),
        });
        await res.arrayBuffer();
        if (!res.ok) errors++;
      } catch {
        errors++;
      }
      durations.push(performance.now() - t0);
    }
  }

  const workers = Array.from({ length: concurrency }, () => worker());
  // Non-blocking DB lock/connection sample taken mid-wave.
  const midWaveDb = new Promise((resolve) =>
    setTimeout(() => resolve(queryPgStats()), 80),
  );
  await Promise.all(workers);
  const dbDuringWave = await midWaveDb;
  const wallMs = performance.now() - started;

  durations.sort((a, b) => a - b);
  const pct = (p) =>
    Number(
      durations[
        Math.min(durations.length - 1, Math.floor((p / 100) * durations.length))
      ].toFixed(2),
    );
  return {
    concurrency,
    totalRequests,
    errors,
    wallMs: Number(wallMs.toFixed(1)),
    requestsPerSecond: Number(((totalRequests / wallMs) * 1000).toFixed(2)),
    p50Ms: pct(50),
    p95Ms: pct(95),
    p99Ms: pct(99),
    dbDuringWave,
  };
}

// Warmup (drain bodies and forbid redirects)
for (const path of routes) {
  const res = await fetch(base + path, {
    redirect: 'error',
    signal: AbortSignal.timeout(5000),
  });
  await res.arrayBuffer();
  if (!res.ok) throw new Error(`Warmup failed on ${path}: HTTP ${res.status}`);
}

const waves = [];
for (const concurrency of [10, 25]) {
  waves.push(await runWave(concurrency, 250));
}
const dbAfter = await queryPgStats();

console.log(
  JSON.stringify(
    {
      scope: '500 total requests (max 25 concurrent workers); sustained-load acceptance pending',
      cpu: cpus()[0]?.model ?? 'unknown',
      node: process.version,
      routes,
      waves,
      dbAfter,
    },
    null,
    2,
  ),
);

if (waves.some((w) => w.errors > 0)) process.exitCode = 1;
