// Live authenticated endpoint permission matrix against the local NestJS API,
// Supabase Auth, and PostgreSQL 18 RLS using the 5 disposable synthetic actors.
// Read-only against existing local fixtures; never prints tokens or passwords.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const apiBase = process.env.AJERNI_API_URL ?? 'http://127.0.0.1:3000/api/v1';
const authBase = process.env.AJERNI_AUTH_URL ?? 'http://127.0.0.1:54321';
const androidCfg = JSON.parse(
  readFileSync('.ajerni-local-supabase/android-demo.json', 'utf8'),
);
const anonKey = androidCfg.AJERNI_SUPABASE_KEY;
const users = JSON.parse(
  readFileSync('.ajerni-local-supabase/gp1-fixture-users.json', 'utf8'),
);

async function signIn(role) {
  const { email, password } = users[role];
  const res = await fetch(`${authBase}/auth/v1/token?grant_type=password`, {
    method: 'POST',
    headers: { apikey: anonKey, 'content-type': 'application/json' },
    body: JSON.stringify({ email, password }),
    signal: AbortSignal.timeout(8000),
  });
  assert.equal(res.status, 200, `Failed to sign in synthetic ${role}`);
  const data = await res.json();
  assert.ok(data.access_token, `Missing access_token for ${role}`);
  return data.access_token;
}

async function call(method, path, token, body) {
  const headers = {};
  if (token) headers.authorization = `Bearer ${token}`;
  if (body !== undefined) headers['content-type'] = 'application/json';
  const res = await fetch(`${apiBase}${path}`, {
    method,
    headers,
    body: body === undefined ? undefined : JSON.stringify(body),
    redirect: 'error',
    signal: AbortSignal.timeout(8000),
  });
  return res;
}

function assertNoStore(res, label) {
  const cc = (res.headers.get('cache-control') ?? '').toLowerCase();
  assert.ok(
    cc.includes('no-store'),
    `Expected Cache-Control: no-store on ${label}, got "${cc}"`,
  );
}

function assertDenied(res, label) {
  assert.ok(
    res.status === 403 || res.status === 404,
    `Expected 403/404 denial on ${label}, got ${res.status}`,
  );
}

const tokens = {
  owner: await signIn('owner'),
  renter: await signIn('renter'),
  outsider: await signIn('outsider'),
  reviewer: await signIn('reviewer'),
  appeal: await signIn('appeal'),
};

const results = [];
async function check(name, fn) {
  await fn();
  results.push({ name, status: 'PASS' });
}

// 1. Profiles
await check('Profiles: all actors read own profile with no-store', async () => {
  for (const role of Object.keys(tokens)) {
    const res = await call('GET', '/profiles/me', tokens[role]);
    assert.equal(res.status, 200, `${role} /profiles/me`);
    assertNoStore(res, `${role} /profiles/me`);
  }
});

// 2. Owner Properties (ownership isolation)
let ownerPropertyId;
await check('Properties/mine: owner sees own listings; outsider denied private detail/discovery/photos', async () => {
  const ownerList = await call('GET', '/properties/mine', tokens.owner);
  assert.equal(ownerList.status, 200);
  assertNoStore(ownerList, 'GET /properties/mine');
  const { items } = await ownerList.json();
  assert.ok(items.length >= 12, 'Expected seeded owner listings');
  ownerPropertyId = items[0].id;

  const outsiderList = await call('GET', '/properties/mine', tokens.outsider);
  assert.equal(outsiderList.status, 200);
  const outsiderItems = (await outsiderList.json()).items;
  assert.ok(
    !outsiderItems.some((p) => p.id === ownerPropertyId),
    'Outsider must not see owner listing in /properties/mine',
  );

  for (const suffix of ['', '/discovery', '/photos']) {
    const ok = await call('GET', `/properties/mine/${ownerPropertyId}${suffix}`, tokens.owner);
    assert.equal(ok.status, 200, `owner /properties/mine/:id${suffix}`);
    assertNoStore(ok, `owner /properties/mine/:id${suffix}`);

    const denied = await call('GET', `/properties/mine/${ownerPropertyId}${suffix}`, tokens.outsider);
    assertDenied(denied, `outsider /properties/mine/:id${suffix}`);
  }
});

// 3. Conversations, Messages & Viewings (participant vs. outsider)
let conversationId;
await check('Conversations/Messages/Viewings: participants read; outsider denied', async () => {
  const renterConvs = await call('GET', '/conversations', tokens.renter);
  assert.equal(renterConvs.status, 200);
  assertNoStore(renterConvs, 'GET /conversations');
  const { items } = await renterConvs.json();
  assert.ok(items.length >= 1, 'Expected at least 1 renter conversation');
  conversationId = items[0].id;

  for (const path of [
    `/conversations/${conversationId}`,
    `/conversations/${conversationId}/messages`,
    `/viewings/conversation/${conversationId}`,
  ]) {
    const rOk = await call('GET', path, tokens.renter);
    assert.equal(rOk.status, 200, `renter ${path}`);
    assertNoStore(rOk, `renter ${path}`);

    const oOk = await call('GET', path, tokens.owner);
    assert.equal(oOk.status, 200, `owner ${path}`);

    const outDenied = await call('GET', path, tokens.outsider);
    assertDenied(outDenied, `outsider ${path}`);
  }
});

// 4. Offers (participant vs. outsider)
await check('Offers: participants read detail; outsider denied', async () => {
  const renterOffers = await call('GET', '/offers', tokens.renter);
  assert.equal(renterOffers.status, 200);
  assertNoStore(renterOffers, 'GET /offers');
  const { items } = await renterOffers.json();
  assert.ok(items.length >= 1, 'Expected at least 1 renter offer');
  const offerId = items[0].id;

  assert.equal((await call('GET', `/offers/${offerId}`, tokens.renter)).status, 200);
  assert.equal((await call('GET', `/offers/${offerId}`, tokens.owner)).status, 200);
  assertDenied(await call('GET', `/offers/${offerId}`, tokens.outsider), 'outsider GET /offers/:id');
});

// 5. Contracts, Property History, Renewal, Demo Signing & Tenancy (participant vs. outsider & staff)
await check('Contracts & Tenancy: participants read & Property History redacted; outsider/staff denied', async () => {
  const renterContracts = await call('GET', '/contracts', tokens.renter);
  assert.equal(renterContracts.status, 200);
  assertNoStore(renterContracts, 'GET /contracts');
  const { items } = await renterContracts.json();
  assert.ok(items.length >= 1, 'Expected at least 1 renter contract');
  const active = items.find((c) => c.status === 'active') ?? items[0];
  const contractId = active.id;

  for (const path of [
    `/contracts/${contractId}`,
    `/contracts/${contractId}/property-history`,
    `/contracts/${contractId}/renewal`,
    `/inspections?contractId=${contractId}`,
    `/maintenance?contractId=${contractId}`,
    `/rent-ledger?contractId=${contractId}`,
    `/deposit-ledger/${contractId}`,
  ]) {
    const rRes = await call('GET', path, tokens.renter);
    assert.equal(rRes.status, 200, `renter ${path}`);
    assertNoStore(rRes, `renter ${path}`);
    if (path.endsWith('/property-history')) {
      const payload = await rRes.json();
      for (const ev of payload.items ?? []) {
        assert.deepEqual(Object.keys(ev).sort(), ['kind', 'recordedAt']);
      }
    }

    const oRes = await call('GET', path, tokens.owner);
    assert.equal(oRes.status, 200, `owner ${path}`);

    const outRes = await call('GET', path, tokens.outsider);
    if (path.includes('?contractId=')) {
      if (outRes.status === 200) {
        const outData = await outRes.json();
        assert.equal((outData.items ?? []).length, 0, `outsider leaked items on ${path}`);
      } else {
        assertDenied(outRes, `outsider ${path}`);
      }
    } else {
      assertDenied(outRes, `outsider ${path}`);
    }
  }

  // Staff reviewer must also be denied private Property History (PR #115 boundary)
  assertDenied(
    await call('GET', `/contracts/${contractId}/property-history`, tokens.reviewer),
    'staff reviewer GET /contracts/:id/property-history',
  );
});

// 6. Staff Moderation, False Listings, Conversation Reports, Simulated Identity & Ownership Queues
await check('Staff queues: reviewer allowed; renter & outsider denied 403', async () => {
  const revAccess = await call('GET', '/moderation/listing-reports/access', tokens.reviewer);
  assert.equal(revAccess.status, 200);
  assert.equal((await revAccess.json()).allowed, true);

  const outAccess = await call('GET', '/moderation/listing-reports/access', tokens.outsider);
  assert.equal(outAccess.status, 200);
  assert.equal((await outAccess.json()).allowed, false);

  for (const path of [
    '/moderation/listing-reports',
    '/moderation/listing-report-appeals',
    '/moderation/listing-reports/false-listing-signals',
    '/conversation-reports/queue',
    '/demo-identity/reviews',
    '/demo-ownership/reviews',
  ]) {
    const staffRes = await call('GET', path, tokens.reviewer);
    assert.equal(staffRes.status, 200, `reviewer ${path}`);
    assertNoStore(staffRes, `reviewer ${path}`);

    const renterRes = await call('GET', path, tokens.renter);
    assertDenied(renterRes, `renter ${path}`);

    const outsiderRes = await call('GET', path, tokens.outsider);
    assertDenied(outsiderRes, `outsider ${path}`);
  }
});

// 7. Favorites, Saved Searches, Notifications, Valuation & Copilot
await check('Private personal endpoints & AI routes enforce auth and no-store', async () => {
  for (const path of [
    '/favorites',
    '/favorites/collections',
    '/saved-searches',
    '/notifications',
    '/notifications/preferences',
    '/valuation/areas',
    '/demo-identity/me',
  ]) {
    const ok = await call('GET', path, tokens.renter);
    assert.equal(ok.status, 200, `renter ${path}`);
    assertNoStore(ok, `renter ${path}`);
  }
  const copilot = await call('POST', '/legal-copilot/ask', tokens.renter, {
    question: 'Who handles routine rental repairs?',
    language: 'en',
  });
  assert.equal(copilot.status, 200, 'renter POST /legal-copilot/ask');
  assertNoStore(copilot, 'renter POST /legal-copilot/ask');
});

console.log(
  JSON.stringify(
    {
      scope: 'Real NestJS + Supabase Auth + PostgreSQL 18 RLS (5 synthetic actors)',
      passed: results.length,
      failed: 0,
      checks: results,
    },
    null,
    2,
  ),
);
