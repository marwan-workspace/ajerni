import { randomBytes, randomUUID } from 'node:crypto';
import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { spawnSync } from 'node:child_process';
import { join } from 'node:path';
import { createClient } from '@supabase/supabase-js';

// Only create generated test accounts in the runner's disposable Auth project.
// Never accept a profile ID from disk as proof of eligibility for a staff role.
export async function seedFixtures(config, dir) {
  if (
    config.SUPABASE_URL !== 'http://127.0.0.1:54321' ||
    config.AJERNI_LOCAL_SUPABASE !== 'true'
  )
    throw Error('Disposable Supabase required');
  const file = join(dir, 'gp1-fixture-users.json');
  const roles = ['owner', 'renter', 'outsider', 'reviewer', 'appeal'];
  if (!existsSync(file)) {
    const users = Object.fromEntries(
      roles.map((role) => [
        role,
        {
          email: 'demo-' + role + '-' + randomUUID() + '@example.test',
          password: 'Aa1!' + randomBytes(18).toString('hex'),
        },
      ]),
    );
    writeFileSync(file, JSON.stringify(users, null, 2), {
      flag: 'wx',
      mode: 0o600,
    });
  }
  const users = JSON.parse(readFileSync(file, 'utf8'));
  const client = (key) =>
    createClient(config.SUPABASE_URL, key, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
  const admin = client(config.SUPABASE_SERVICE_ROLE_KEY);
  const statements = [];
  for (const role of roles) {
    const { email, password } = users[role];
    if (
      !new RegExp('^demo-' + role + '-[a-f0-9-]{36}@example[.]test$').test(
        email,
      ) ||
      !/^Aa1![a-f0-9]{36}$/.test(password)
    )
      throw Error('Invalid synthetic fixture');
    const auth = client(config.SUPABASE_ANON_KEY);
    let login = await auth.auth.signInWithPassword({ email, password });
    if (login.error) {
      if (login.error.code !== 'invalid_credentials')
        throw Error('Local test sign-in unavailable');
      const result = await admin.auth.admin.createUser({
        email,
        password,
        email_confirm: true,
        app_metadata: { ajerni_fixture: role },
      });
      if (result.error) throw Error('Unable to provision synthetic ' + role);
      login = await auth.auth.signInWithPassword({ email, password });
    }
    const user = login.data.user;
    if (
      !user ||
      user.app_metadata.ajerni_fixture !== role ||
      !/^[a-f0-9-]{36}$/.test(user.id)
    )
      throw Error('Unrecognized local fixture');
    const staff = ['reviewer', 'appeal'].includes(role);
    const profile = staff ? 'admin' : role === 'owner' ? 'lessor' : 'tenant';
    statements.push(
      `insert into public.profiles(id,full_name,role,is_verified) values ('${user.id}','GP1 ${role}','${profile}',${role === 'owner'}) on conflict(id) do nothing;`,
    );
    if (staff) {
      for (const table of [
        'listing_report_reviewers',
        'conversation_report_reviewers',
        ...(role === 'reviewer'
          ? ['identity_reviewers', 'ownership_reviewers']
          : []),
      ]) {
        statements.push(
          `insert into ajerni_internal.${table}(profile_id) values ('${user.id}') on conflict do nothing;`,
        );
      }
    }
    if (role === 'owner') {
      statements.push(
        `set local ajerni.fixture_owner = '${user.id}';`,
        readFileSync(new URL('./fixture-rentals.sql', import.meta.url), 'utf8'),
        readFileSync(new URL('./fixture-extra-rentals.sql', import.meta.url), 'utf8'),
      );
      statements.push(`insert into public.properties(owner_id,title,city,address_line,listing_purpose,rental_price_monthly,status)
      select '${user.id}','GP1 Rainbow Street apartment','Amman','Synthetic unit 17','rent',350,'available'
      where not exists (select 1 from public.properties where owner_id='${user.id}' and title='GP1 Rainbow Street apartment');`);
    }
    await auth.auth.signOut({ scope: 'local' });
  }
  const result = spawnSync(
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
      input: 'begin;\n' + statements.join('\n') + '\ncommit;',
      encoding: 'utf8',
      windowsHide: true,
    },
  );
  if (result.status !== 0)
    throw Error(
      'Local profile seed failed: ' +
        (result.stderr?.split('\n')[0] ?? 'docker'),
    );
  console.log(
    'Five test users ready. Read gp1-fixture-users.json only in the ignored disposable project.',
  );
}
