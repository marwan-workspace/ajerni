// Representative sustained-load, latency, connection-pool, and PostgreSQL 18
// lock-wait measurement against the disposable local API + Supabase Auth + PG 18 stack.
// Runs a 5s warmup followed by a configurable steady-state window (default 60s)
// at 20 concurrent workers across 8 mixed public and authenticated JWT routes,
// sampling PostgreSQL 18 stats every 10 seconds to detect drift, pool saturation,
// lock waits, or deadlocks. Never prints tokens or passwords.
import { execFile } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { cpus } from 'node:os';
import { resolve } from 'node:path';
import { promisify } from 'node:util';

const execFileAsync = promisify(execFile);
const repoRoot = resolve(import.meta.dirname, '..');
const apiBase = (
  process.env.AJERNI_API_URL ?? 'http://127.0.0.1:3000/api/v1'
).replace(/\/+$/, '');
const authBase = (
  process.env.AJERNI_AUTH_URL ?? 'http://127.0.0.1:54321'
).replace(/\/+$/, '');

function argNum(flag, fallback) {
  const match = process.argv.find((a) => a.startsWith(`${flag}=`));
  if (!match) return fallback;
  const n = Number(match.slice(flag.length + 1));
  return Number.isFinite(n) && n > 0 ? n : fallback;
}

const durationSec = argNum('--duration', 60);
const concurrency = argNum('--concurrency', 20);
const warmupSec = argNum('--warmup', 5);
const sampleIntervalSec = argNum('--sample-interval', 10);

const androidCfg = JSON.parse(
  readFileSync(
    resolve(repoRoot, '.ajerni-local-supabase/android-demo.json'),
    'utf8',
  ),
);
const users = JSON.parse(
  readFileSync(
    resolve(repoRoot, '.ajerni-local-supabase/gp1-fixture-users.json'),
    'utf8',
  ),
);

async function signIn(role) {
  const { email, password } = users[role];
  const res = await fetch(`${authBase}/auth/v1/token?grant_type=password`, {
    method: 'POST',
    headers: {
      apikey: androidCfg.AJERNI_SUPABASE_KEY,
      'content-type': 'application/json',
    },
    body: JSON.stringify({ email, password }),
    redirect: 'error',
    signal: AbortSignal.timeout(8000),
  });
  if (res.status !== 200) {
    throw new Error(`Failed to sign in synthetic ${role}: HTTP ${res.status}`);
  }
  const data = await res.json();
  if (!data.access_token) throw new Error(`Missing access_token for ${role}`);
  return data.access_token;
}

async function queryPgStats() {
  try {
    const sql = `
      SELECT json_build_object(
        'max_connections', current_setting('max_connections')::int,
        'total_connections', (SELECT count(*) FROM pg_stat_activity),
        'active_connections', (SELECT count(*) FROM pg_stat_activity WHERE state = 'active'),
        'idle_connections', (SELECT count(*) FROM pg_stat_activity WHERE state = 'idle'),
        'waiting_locks', (SELECT count(*) FROM pg_locks WHERE NOT granted),
        'deadlocks', (SELECT coalesce(sum(deadlocks), 0) FROM pg_stat_database WHERE datname = current_database()),
        'xact_commit', (SELECT xact_commit FROM pg_stat_database WHERE datname = current_database()),
        'xact_rollback', (SELECT xact_rollback FROM pg_stat_database WHERE datname = current_database()),
        'blks_hit', (SELECT blks_hit FROM pg_stat_database WHERE datname = current_database()),
        'blks_read', (SELECT blks_read FROM pg_stat_database WHERE datname = current_database())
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

const renterToken = await signIn('renter');
const ownerToken = await signIn('owner');
const sampleListingId = '00dd7600-4452-4000-8000-000000000001';

const workload = [
  { name: 'GET /health', path: '/health', token: null },
  { name: 'GET /properties?limit=20', path: '/properties?limit=20', token: null },
  {
    name: 'GET /properties (Amman rent <=350)',
    path: '/properties?purpose=rent&city=Amman&maxPriceJod=350',
    token: null,
  },
  {
    name: 'GET /properties/:id',
    path: `/properties/${sampleListingId}`,
    token: null,
  },
  { name: 'GET /profiles/me (auth)', path: '/profiles/me', token: renterToken },
  {
    name: 'GET /properties/mine (auth)',
    path: '/properties/mine',
    token: ownerToken,
  },
  {
    name: 'GET /conversations (auth)',
    path: '/conversations',
    token: renterToken,
  },
  { name: 'GET /contracts (auth)', path: '/contracts', token: renterToken },
];

function summarizeDurations(arr) {
  if (arr.length === 0) return { count: 0, p50Ms: 0, p95Ms: 0, p99Ms: 0, maxMs: 0 };
  const sorted = [...arr].sort((a, b) => a - b);
  const pct = (p) =>
    Number(
      sorted[Math.min(sorted.length - 1, Math.floor((p / 100) * sorted.length))].toFixed(2),
    );
  return {
    count: sorted.length,
    p50Ms: pct(50),
    p95Ms: pct(95),
    p99Ms: pct(99),
    maxMs: Number(sorted[sorted.length - 1].toFixed(2)),
  };
}

async function runPhase(label, phaseSeconds, recordIntervals) {
  const stopAt = performance.now() + phaseSeconds * 1000;
  const started = performance.now();
  const allDurations = [];
  const perRoute = Object.fromEntries(
    workload.map((w) => [w.name, { durations: [], errors: 0 }]),
  );
  let totalRequests = 0;
  let totalErrors = 0;
  let cursor = 0;

  let windowDurations = [];
  let windowErrors = 0;
  const intervals = [];
  const pendingSamples = [];
  let timer = null;

  if (recordIntervals) {
    let elapsed = 0;
    timer = setInterval(() => {
      elapsed += sampleIntervalSec;
      const snapElapsed = elapsed;
      const snapDurations = windowDurations;
      const snapErrors = windowErrors;
      windowDurations = [];
      windowErrors = 0;
      const p = queryPgStats().then((db) => {
        intervals.push({
          elapsedSec: snapElapsed,
          windowRequests: snapDurations.length,
          windowRps: Number(
            (snapDurations.length / sampleIntervalSec).toFixed(2),
          ),
          windowErrors: snapErrors,
          latency: summarizeDurations(snapDurations),
          db,
        });
      });
      pendingSamples.push(p);
    }, sampleIntervalSec * 1000);
  }

  async function worker() {
    while (performance.now() < stopAt) {
      const item = workload[cursor++ % workload.length];
      const headers = item.token ? { authorization: `Bearer ${item.token}` } : {};
      const t0 = performance.now();
      try {
        const res = await fetch(`${apiBase}${item.path}`, {
          headers,
          redirect: 'error',
          signal: AbortSignal.timeout(8000),
        });
        await res.arrayBuffer();
        const dt = performance.now() - t0;
        totalRequests++;
        allDurations.push(dt);
        windowDurations.push(dt);
        perRoute[item.name].durations.push(dt);
        if (!res.ok) {
          totalErrors++;
          windowErrors++;
          perRoute[item.name].errors++;
        }
      } catch {
        const dt = performance.now() - t0;
        totalRequests++;
        totalErrors++;
        windowErrors++;
        allDurations.push(dt);
        windowDurations.push(dt);
        perRoute[item.name].durations.push(dt);
        perRoute[item.name].errors++;
      }
    }
  }

  await Promise.all(Array.from({ length: concurrency }, () => worker()));
  if (timer) clearInterval(timer);
  await Promise.all(pendingSamples);
  intervals.sort((a, b) => a.elapsedSec - b.elapsedSec);
  const wallMs = performance.now() - started;

  return {
    label,
    durationSec: Number((wallMs / 1000).toFixed(2)),
    concurrency,
    totalRequests,
    totalErrors,
    errorRatePct:
      totalRequests > 0 ? Number(((totalErrors / totalRequests) * 100).toFixed(4)) : 0,
    requestsPerSecond: Number(((totalRequests / wallMs) * 1000).toFixed(2)),
    overallLatency: summarizeDurations(allDurations),
    perRoute: Object.fromEntries(
      Object.entries(perRoute).map(([k, v]) => [
        k,
        { errors: v.errors, ...summarizeDurations(v.durations) },
      ]),
    ),
    intervals,
  };
}

const dbBefore = await queryPgStats();
const warmup = await runPhase('warmup', warmupSec, false);
const steady = await runPhase('steady-state', durationSec, true);
const dbAfter = await queryPgStats();

const peakConnections = Math.max(
  dbBefore.total_connections ?? 0,
  dbAfter.total_connections ?? 0,
  ...steady.intervals.map((i) => i.db?.total_connections ?? 0),
);
const maxWaitingLocks = Math.max(
  dbBefore.waiting_locks ?? 0,
  dbAfter.waiting_locks ?? 0,
  ...steady.intervals.map((i) => i.db?.waiting_locks ?? 0),
);
const deadlocksDelta = (dbAfter.deadlocks ?? 0) - (dbBefore.deadlocks ?? 0);
const hitDelta = (dbAfter.blks_hit ?? 0) - (dbBefore.blks_hit ?? 0);
const readDelta = (dbAfter.blks_read ?? 0) - (dbBefore.blks_read ?? 0);
const cacheHitPct =
  hitDelta + readDelta > 0
    ? Number(((hitDelta / (hitDelta + readDelta)) * 100).toFixed(3))
    : 100;

const report = {
  scope: `Local sustained-load test (${durationSec}s steady-state after ${warmupSec}s warmup, ${concurrency} concurrent workers, 8 mixed public + authenticated JWT routes against NestJS + Supabase Auth + PG 18)`,
  cpu: cpus()[0]?.model ?? 'unknown',
  node: process.version,
  warmup: {
    durationSec: warmup.durationSec,
    totalRequests: warmup.totalRequests,
    totalErrors: warmup.totalErrors,
    requestsPerSecond: warmup.requestsPerSecond,
  },
  steadyState: steady,
  dbSummary: {
    maxConnectionsLimit: dbAfter.max_connections ?? null,
    peakObservedConnections: peakConnections,
    maxWaitingLocks,
    deadlocksDelta,
    commitsDelta: (dbAfter.xact_commit ?? 0) - (dbBefore.xact_commit ?? 0),
    rollbacksDelta: (dbAfter.xact_rollback ?? 0) - (dbBefore.xact_rollback ?? 0),
    bufferCacheHitPct: cacheHitPct,
  },
};

console.log(JSON.stringify(report, null, 2));

if (
  warmup.totalErrors > 0 ||
  steady.totalErrors > 0 ||
  deadlocksDelta > 0
) {
  process.exitCode = 1;
}
