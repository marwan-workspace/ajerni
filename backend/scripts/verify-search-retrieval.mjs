// Run the original 31 membership checks even after a rehearsal reserved a home.
// The two SQL catalogues receive fresh UUID namespaces for this run only.
import { randomUUID } from 'node:crypto';
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';

const root = resolve(import.meta.dirname, '../..');
const first = randomUUID().slice(0, 24);
const extra = randomUUID().slice(0, 24);
function catalogue(file, prefix, namespace) {
  const sql = readFileSync(new URL(file, import.meta.url), 'utf8');
  if (!sql.includes(prefix)) throw new Error('Unexpected fixture format');
  return sql.replace(prefix, namespace);
}
function execute(input) {
  execFileSync('docker', ['exec', '-i', 'supabase_db_ajerni-local',
    'psql', '-X', '-v', 'ON_ERROR_STOP=1', '-U', 'postgres', '-d', 'postgres'],
  { input, stdio: ['pipe', 'ignore', 'inherit'], windowsHide: true });
}
const ids = (prefix, n) => Array.from({length: n}, (_, i) =>
  "'" + prefix + String(i + 1).padStart(12, '0') + "'").join(',');
const created = [ids(first, 12), ids(extra, 6)].join(',');
execute(`begin;
  select set_config('ajerni.fixture_owner', (select owner_id::text from public.properties
    where id = '00dd7600-4452-4000-8000-000000000001'), true);
  do $$ begin
    if exists(select 1 from public.properties where id in (${created})) then
      raise exception 'Fixture collision';
    end if;
  end $$;
  ${catalogue('fixture-rentals.sql', '00dd7600-4452-4000-8000-', first)}
  ${catalogue('fixture-extra-rentals.sql', '00dd7601-4452-4000-8000-', extra)}
  commit;`);
try {
  const options = {
    cwd: root, stdio: 'inherit', windowsHide: true,
    env: {...process.env, AJERNI_SEARCH_DEMO: '1', AJERNI_SEARCH_FIRST: first, AJERNI_SEARCH_EXTRA: extra},
  };
  const args = ['test', '--no-pub', '-r', 'expanded', 'test/fixture_rental_retrieval_test.dart'];
  if (process.platform === 'win32') {
    execFileSync('cmd.exe', ['/d', '/c', 'flutter', ...args], options);
  } else {
    execFileSync('flutter', args, options);
  }
} finally {
  execute(`delete from public.properties where id in (${created}) and status = 'available';`);
}
