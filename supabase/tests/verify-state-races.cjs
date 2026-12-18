const { spawn } = require('node:child_process');
const { readFile } = require('node:fs/promises');
const { join } = require('node:path');
const { setTimeout: delay } = require('node:timers/promises');

function connection(args) {
  if (args.length === 2 && args[0] === '--docker' && /^[a-f0-9]{12,64}$/.test(args[1])) {
    return (app) => ['docker', ['exec', '-i', '-e', 'PGAPPNAME=' + app, args[1], 'psql', '-U', 'postgres']];
  }
  if (args.length !== 3 || args[0] !== '--psql') throw new Error('Supply a disposable fixture connection');
  const target = new URL(args[2]);
  if (target.protocol !== 'postgresql:' || target.hostname !== '127.0.0.1'
      || target.username !== 'fixture_admin' || target.password || target.search || target.hash
      || target.pathname !== '/postgres' || !target.port) {
    throw new Error('Local mode requires the loopback fixture database');
  }
  return () => [args[1], ['-d', target.href]];
}

const connect = connection(process.argv.slice(2));
const owner = 'c1100000-0000-4000-8000-000000000001';
const property = 'c1200000-0000-4000-8000-000000000001';
const beginAs = (actor) => "begin;\nset local lock_timeout='15s';\nset local statement_timeout='20s';\n" +
  "set local role authenticated;\nselect set_config('request.jwt.claim.sub','" + actor + "',true);\n";
const beginOwner = beginAs(owner);

function session(app) {
  const [command, args] = connect(app);
  const child = spawn(command, [...args, '-X', '-Atq', '-v', 'ON_ERROR_STOP=1', '-v', 'VERBOSITY=verbose'], {
    env: { ...process.env, PGAPPNAME: app },
    windowsHide: true,
  });
  let out = '';
  let error = '';
  child.stdout.setEncoding('utf8').on('data', (value) => { out += value; });
  child.stderr.setEncoding('utf8').on('data', (value) => { error += value; });
  child.stdin.on('error', (err) => { error += err.message; });
  const done = new Promise((resolve) => {
    child.on('error', (err) => { error += err.message; });
    child.on('close', (code) => resolve({ code, out: out.trim(), error: error.trim() }));
  });
  return { child, done };
}

async function query(sql) {
  const observer = session('ajerni_fixture_observer');
  observer.child.stdin.end(sql + '\n');
  const result = await observer.done;
  if (result.code !== 0) throw new Error(result.error || 'Fixture observer failed');
  return result.out;
}

async function waitFor(sql, message) {
  const deadline = Date.now() + 10_000;
  while (Date.now() < deadline) {
    if (await query(sql) === 't') return;
    await delay(120);
  }
  throw new Error(message);
}

async function race(name, winner, contender, expectedCode, verify, holderBegin = beginOwner) {
  const holderName = 'ajerni_fixture_' + name + '_holder';
  const contenderName = 'ajerni_fixture_' + name + '_contender';
  const holder = session(holderName);
  let challenger;
  try {
    holder.child.stdin.write(holderBegin + winner + "\nselect 'ajerni_holder_ready';\n");
    await waitFor(
      "select exists (select 1 from pg_stat_activity where application_name='" + holderName +
      "' and state='idle in transaction' and query like '%ajerni_holder_ready%');",
      name + ' winner did not hold an uncommitted decision',
    );
    challenger = session(contenderName);
    challenger.child.stdin.end(beginOwner + contender + '\ncommit;\n');
    await waitFor(
      "select exists (select 1 from pg_stat_activity c join pg_stat_activity h " +
      "on h.pid = any(pg_blocking_pids(c.pid)) where c.application_name='" + contenderName +
      "' and h.application_name='" + holderName + "');",
      name + ' challenge did not block on the winner transaction',
    );
    holder.child.stdin.end('commit;\n');
    const [first, second] = await Promise.all([holder.done, challenger.done]);
    const expectedOutcome = expectedCode === null
      ? second.code === 0
      : second.code === 3 && second.error.includes('ERROR:  ' + expectedCode + ':');
    if (first.code !== 0 || !expectedOutcome) {
      throw new Error(name + ' unexpected race outcome: ' + JSON.stringify({ first, second }));
    }
    if (await query(verify) !== 't') throw new Error(name + ' final state invariant failed');
    const outcome = expectedCode === null
      ? 'both succeeded with the expected final state.'
      : 'exactly one succeeded.';
    process.stdout.write(name + ': observed two overlapping transactions; ' + outcome + '\n');
  } finally {
    if (!holder.child.stdin.destroyed && !holder.child.stdin.writableEnded) holder.child.stdin.end('rollback;\n');
    await Promise.all([holder.done, challenger?.done]);
  }
}

function ids(value) {
  const rows = value.split(/\r?\n/);
  if (rows.length !== 2 || rows.some((id) => !/^[a-f0-9-]{36}$/.test(id))) throw new Error('Expected two fixture UUIDs');
  return rows;
}

async function verifyReminderWorkers(first, second) {
  await query("update public.viewing_appointments set status='confirmed'," +
    " starts_at=now()+interval '10 minutes', ends_at=now()+interval '40 minutes' where id='" + first + "';" +
    "update public.viewing_appointments set status='confirmed'," +
    " starts_at=now()+interval '45 minutes', ends_at=now()+interval '75 minutes' where id='" + second + "';");
  const holder = session('ajerni_fixture_reminder_holder');
  try {
    holder.child.stdin.write("begin; set local role service_role;\n" +
      "select public.dispatch_viewing_reminders(1);\nselect 'ajerni_reminder_ready';\n");
    await waitFor(
      "select exists (select 1 from pg_stat_activity where application_name='ajerni_fixture_reminder_holder'" +
      " and state='idle in transaction' and query like '%ajerni_reminder_ready%');",
      'First reminder worker did not hold an uncommitted batch',
    );
    const secondBatch = await query("set statement_timeout='3s'; set role service_role;" +
      "select public.dispatch_viewing_reminders(1);");
    if (secondBatch !== '2') throw new Error('Second reminder worker did not skip the locked appointment');
    holder.child.stdin.end('commit;\n');
    const firstBatch = await holder.done;
    if (firstBatch.code !== 0 || firstBatch.out.replaceAll('\r', '') !== '2\najerni_reminder_ready' || await query(
      "select count(*) = 4 and count(distinct (resource_id, recipient_id)) = 4 from public.notifications" +
      " where kind='viewing_reminder' and resource_id in ('" + first + "','" + second + "');",
    ) !== 't') throw new Error('Two reminder workers did not create one notice per recipient and appointment');
    process.stdout.write('reminders: concurrent batches skipped locked work and delivered each notice once.\n');
  } finally {
    if (!holder.child.stdin.destroyed && !holder.child.stdin.writableEnded) holder.child.stdin.end('rollback;\n');
    await holder.done;
  }
}

async function run() {
  if (await query("select to_regnamespace('ajerni_disposable_fixture') is not null;") !== 't') {
    throw new Error('Refusing to seed outside the disposable fixture database');
  }
  await query(await readFile(join(__dirname, 'fixture-state-races.sql'), 'utf8'));

  const [firstOffer, secondOffer] = ids(await query(
    "select id from public.rental_offers where property_id='" + property + "' order by bidder_id;",
  ));
  const accept = (id, key) => "select public.write_rental_offer('" + key +
    "','accept', p_offer_id => '" + id + "', p_expected_revision => 1);";
  await race('offer',
    accept(firstOffer, 'c1500000-0000-4000-8000-000000000001'),
    accept(secondOffer, 'c1500000-0000-4000-8000-000000000002'),
    'P0001',
    "select (select count(*) from public.rental_offers where property_id='" + property +
    "' and status='accepted' and accepted_revision=1)=1 and exists " +
    "(select 1 from public.rental_offers where id='" + firstOffer + "' and status='accepted') and exists " +
    "(select 1 from public.rental_offers where id='" + secondOffer + "' and status='pending') and exists " +
    "(select 1 from public.properties where id='" + property + "' and status='reserved');",
  );

  const [firstViewing, secondViewing] = ids(await query(
    "select v.id from public.viewing_appointments v join public.listing_conversations c on c.id = v.conversation_id " +
    "where c.property_id='" + property + "' order by v.inquirer_id;",
  ));
  const confirm = (id) => "select public.decide_listing_viewing('" + id + "','confirm');";
  await race('viewing', confirm(firstViewing), confirm(secondViewing), '23P01',
    "select exists (select 1 from public.viewing_appointments where id='" + firstViewing + "' and status='confirmed')" +
    " and exists (select 1 from public.viewing_appointments where id='" + secondViewing + "' and status='requested');",
  );
  await verifyReminderWorkers(firstViewing, secondViewing);

  const subscriber = 'c1100000-0000-4000-8000-000000000002';
  const search = 'c1600000-0000-4000-8000-000000000001';
  const draft = 'c1200000-0000-4000-8000-000000000002';
  await query(`
    update public.profiles set is_verified=true where id='${owner}';
    insert into public.saved_searches(profile_id,id,name,city,alerts_enabled)
    values ('${subscriber}','${search}','Concurrent opt-out','Amman',true);
    insert into public.properties(id,owner_id,title,city,address_line,listing_purpose,rental_price_monthly,status)
    values ('${draft}','${owner}','Concurrent publication','Amman','Synthetic address','rent',350,'draft');
  `);
  await race('search_opt_out',
    `select public.set_saved_search_alerts('${search}',false);`,
    `select public.publish_property('${draft}');`,
    null,
    `select exists (select 1 from public.properties where id='${draft}' and status='available')
      and exists (select 1 from public.saved_searches where id='${search}' and not alerts_enabled)
      and not exists (select 1 from public.notifications where kind='saved_search_match' and resource_id='${draft}');`,
    beginAs(subscriber),
  );

  const rental = 'c1800000-0000-4000-8000-000000000001';
  await query(`insert into public.contracts
    (id,property_id,lessor_id,tenant_id,agreement_type,total_agreed_price,start_date,status)
    values ('${rental}','${property}','${owner}','${subscriber}','rent',4200,current_date,'active');`);
  const hold = (key, fils) => `select public.record_simulated_deposit(
    '${rental}','${key}','propose_hold',null,${fils},null);`;
  await race('deposit_proposal',
    hold('c1800000-0000-4000-8000-000000000002', 315005),
    hold('c1800000-0000-4000-8000-000000000003', 330000),
    'P0001',
    `select count(*)=1 and min(deposit_fils)=315005
      from ajerni_internal.simulated_deposit_events where contract_id='${rental}';`,
  );

  const uploadKey = 'c1700000-0000-4000-8000-000000000001';
  const reservePhoto = `select public.reserve_listing_photo('${draft}', '${uploadKey}', 'image/png');`;
  await race('photo_retry', reservePhoto, reservePhoto, null,
    `select count(*)=1 from public.listing_photo_uploads where property_id='${draft}' and request_id='${uploadKey}';`,
  );
  const photoPath = await query(`select object_path from public.listing_photo_uploads where request_id='${uploadKey}';`);
  if (!/^[a-f0-9-]{36}\/[a-f0-9-]{36}\.png$/.test(photoPath)) throw new Error('Expected a fixture photo key');
  await race('photo_archive',
    `select public.archive_owned_property('${draft}');`,
    `select set_config('fixture.storage_operation','object.upload',true);
      insert into storage.objects(bucket_id,name) values ('listing-photo-quarantine','${photoPath}');`,
    '42501',
    `select exists (select 1 from public.properties where id='${draft}' and status='archived')
      and not exists (select 1 from storage.objects where bucket_id='listing-photo-quarantine' and name='${photoPath}');`,
  );

  const [draftContract, v1] = ids(await query(`
    begin;
    set local role authenticated;
    do $$
    begin
      perform set_config('request.jwt.claim.sub','${owner}',true);
      perform public.draft_contract_from_offer('${firstOffer}');
    end $$;
    commit;
    select id from (
      select 1 as ord, c.id from public.contracts c where c.offer_id='${firstOffer}' and c.renewal_request_id is null
      union all
      select 2 as ord, v.id from public.contract_versions v
        join public.contracts c on c.id=v.contract_id
        where c.offer_id='${firstOffer}' and c.renewal_request_id is null and v.version_no=1
    ) seeded order by ord;
  `));
  const proposeRevision = (key, rent) =>
    `select public.propose_contract_version('${draftContract}','${v1}','${key}','${rent}',(current_date + 10)::date,null::date);`;
  await race('contract_revision',
    proposeRevision('c1900000-0000-4000-8000-000000000001', '350.251'),
    proposeRevision('c1900000-0000-4000-8000-000000000002', '350.252'),
    'P0001',
    `select (select count(*) from public.contract_versions where contract_id='${draftContract}')=2
      and exists (select 1 from public.contract_versions where contract_id='${draftContract}'
        and version_no=2 and previous_version_id='${v1}' and created_by='${subscriber}'
        and monthly_rent=350.251)
      and not exists (select 1 from public.contract_versions where contract_id='${draftContract}'
        and monthly_rent=350.252);`,
    beginAs(subscriber),
  );
}

run().catch((err) => {
  process.stderr.write(err.message + '\n');
  process.exitCode = 1;
});
