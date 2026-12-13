// Import a trainer-produced snapshot into the named disposable project only.
import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
const raw = readFileSync(process.argv[2]);
const value = JSON.parse(raw);
if (
  value.schema !== 1 ||
  !value.models ||
  raw.length > 450000 ||
  /https?:|@|"url"|"property_group_id"|"observed_on"/i.test(raw.toString())
) {
  throw new Error(
    'Expected a small aggregate artifact without listing records',
  );
}
const revision = createHash('sha256').update(raw).digest('hex');
execFileSync(
  'docker',
  [
    'exec',
    '-i',
    'supabase_db_ajerni-local',
    'psql',
    '-Xq',
    '-v',
    'ON_ERROR_STOP=1',
    '-U',
    'postgres',
  ],
  {
    input: `begin;
  lock table ajerni_internal.market_snapshots in exclusive mode;
  update ajerni_internal.market_snapshots set active=false where active;
  insert into ajerni_internal.market_snapshots (revision,document,active)
    values ('${revision}',convert_from(decode('${raw.toString('base64')}','base64'),'UTF8')::jsonb,true)
    on conflict (revision) do update set active=true;
  commit;`,
  },
);
console.log('Active local market revision', revision);
