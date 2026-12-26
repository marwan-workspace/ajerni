// Live authenticated endpoint permission matrix against the local NestJS API,
// Supabase Auth, and PostgreSQL 18 RLS using all 5 disposable synthetic actors.
// Records deduplicated canonical OpenAPI operation keys ('METHOD /api/v1/...')
// separately for authorized success, real outsider/role denial (403/404 or RLS
// survival), invalid-input rejection (400), and unauthenticated/invalid-JWT (401).
// Round-trip checks (Checks 2-5) clean up temporary rows in finally blocks;
// isolated full-lifecycle checks (Checks 13-15) use a fresh disposable user and
// disposable listing (archived/marked rented in finally so public discovery stays
// clean) against the disposable local stack. Never prints tokens or passwords.
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { readFileSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';

const repoRoot = resolve(import.meta.dirname, '..', '..');
const apiBase = (
  process.env.AJERNI_API_URL ?? 'http://127.0.0.1:3000/api/v1'
).replace(/\/+$/, '');
const authBase = (
  process.env.AJERNI_AUTH_URL ?? 'http://127.0.0.1:54321'
).replace(/\/+$/, '');

function isLoopbackUrl(urlStr) {
  const host = new URL(urlStr).hostname.toLowerCase();
  return host === '127.0.0.1' || host === 'localhost' || host === '::1' || host === '[::1]';
}
if (
  (!isLoopbackUrl(apiBase) || !isLoopbackUrl(authBase)) &&
  process.env.AJERNI_ALLOW_REMOTE_MUTATION !== '1'
) {
  throw new Error(
    `Refusing to run mutating permission matrix against non-loopback target (${apiBase} / ${authBase}) without AJERNI_ALLOW_REMOTE_MUTATION=1`,
  );
}
const fixtureDir = process.env.AJERNI_LOCAL_PROJECT || resolve(repoRoot, '.ajerni-local-supabase');
const androidCfg = JSON.parse(
  readFileSync(
    resolve(fixtureDir, 'android-demo.json'),
    'utf8',
  ),
);
const anonKey = androidCfg.AJERNI_SUPABASE_PUBLIC_KEY ?? androidCfg.AJERNI_SUPABASE_KEY;
assert.ok(typeof anonKey === 'string' && anonKey.trim(), 'Generate the local Android config first');
const users = JSON.parse(
  readFileSync(
    resolve(fixtureDir, 'gp1-fixture-users.json'),
    'utf8',
  ),
);

async function signIn(role) {
  const { email, password } = users[role];
  const res = await fetch(`${authBase}/auth/v1/token?grant_type=password`, {
    method: 'POST',
    headers: { apikey: anonKey, 'content-type': 'application/json' },
    body: JSON.stringify({ email, password }),
    redirect: 'error',
    signal: AbortSignal.timeout(8000),
  });
  assert.equal(res.status, 200, `Failed to sign in synthetic ${role}`);
  const data = await res.json();
  assert.ok(data.access_token, `Missing access_token for ${role}`);
  return data.access_token;
}

async function call(method, path, token, body, extraHeaders = {}) {
  const headers = { ...extraHeaders };
  if (token) headers.authorization = `Bearer ${token}`;
  if (body !== undefined) headers['content-type'] = 'application/json';
  return fetch(`${apiBase}${path}`, {
    method,
    headers,
    body: body === undefined ? undefined : JSON.stringify(body),
    redirect: 'error',
    signal: AbortSignal.timeout(8000),
  });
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

const successOps = new Set();
const deniedOps = new Set();
const invalidOps = new Set();
const unauthOps = new Set();

function recordSuccess(op) {
  successOps.add(op);
}
function recordDenied(op) {
  deniedOps.add(op);
}
function recordInvalid(op) {
  invalidOps.add(op);
}
function recordUnauth(op) {
  unauthOps.add(op);
}

const results = [];
async function check(name, fn) {
  await fn();
  results.push({ name, status: 'PASS' });
}

const isolated = new Set();
const utilities = new Set();
async function utility(method, path, body) {
  for (const token of [tokens.outsider, tokens.renter]) {
    const response = await call(method, path, token, body);
    assert.equal(response.status, 200, path);
    assertNoStore(response, path);
    const result = await response.json();
    assert.ok(result && typeof result === 'object', path);
    if (token === tokens.renter) {
      utilities.add(method + ' /api/v1' + path);
      return result;
    }
  }
}
const contract = JSON.parse(readFileSync(resolve(repoRoot, 'docs/api/openapi.json'), 'utf8'));
const protectedOps = [];
for (const [template, methods] of Object.entries(contract.paths)) {
  for (const [verb, spec] of Object.entries(methods)) {
    if (spec.security?.length) protectedOps.push(verb.toUpperCase() + ' ' + template);
  }
}
assert.ok(protectedOps.length > 0);
await check('Every protected operation rejects anonymous requests before handling input', async () => {
  for (const op of protectedOps) {
    const [method, template] = op.split(' ');
    const path = template.slice('/api/v1'.length).replace(/[{][^}]+[}]/g, () => randomUUID());
    const result = await call(method, path, null, ['PUT','POST','PATCH'].includes(method) ? {} : undefined);
    assert.equal(result.status, 401, op);
    const { error } = await result.json();
    assert.equal(error.code, 'AUTHENTICATION_REQUIRED', op);
    recordUnauth(op);
  }
});

async function privateRead(path, token) {
  const response = await call('GET', path, token);
  assert.equal(response.status, 200, path);
  assertNoStore(response, path);
  return response.json();
}
async function visible(path, token, id) {
  const { items } = await privateRead(path, token);
  assert.ok(Array.isArray(items), path);
  return items.some((item) => item.id === id);
}
async function isolatedList(path, token, id) {
  assert.ok(id, path);
  assert.equal(await visible(path, token, id), true, path + ' missing private fixture');
  assert.equal(await visible(path, tokens.outsider, id), false, path + ' leaked private fixture');
  isolated.add('GET /api/v1' + path);
}

// 1. Health & Public Properties / Photos
let publicPropertyId;
await check('Health & Public Properties: liveness, readiness, public listing list/detail/photos', async () => {
  for (const path of ['/health', '/health/ready']) {
    const res = await call('GET', path, null);
    assert.equal(res.status, 200, `GET ${path}`);
    assertNoStore(res, `GET ${path}`);
    recordSuccess(`GET /api/v1${path}`);
  }
  const listRes = await call('GET', '/properties?limit=12', null);
  assert.equal(listRes.status, 200, 'GET /properties');
  assertNoStore(listRes, 'GET /properties');
  const { items } = await listRes.json();
  assert.ok(Array.isArray(items) && items.length >= 1, 'Expected public listings');
  publicPropertyId = items[0].id;
  recordSuccess('GET /api/v1/properties');

  // Invalid search filter rejected with 400
  const badSearch = await call('GET', '/properties?minAreaSqm=200&maxAreaSqm=100', null);
  assert.equal(badSearch.status, 400, 'Inverted area bounds must return 400');
  recordInvalid('GET /api/v1/properties');

  const detailRes = await call('GET', `/properties/${publicPropertyId}`, null);
  assert.equal(detailRes.status, 200, 'GET /properties/:id');
  assertNoStore(detailRes, 'GET /properties/:id');
  recordSuccess('GET /api/v1/properties/{id}');

  const photosRes = await call('GET', `/properties/${publicPropertyId}/photos`, null);
  assert.equal(photosRes.status, 200, 'GET /properties/:id/photos');
  assertNoStore(photosRes, 'GET /properties/:id/photos');
  recordSuccess('GET /api/v1/properties/{propertyId}/photos');
});

// 2. Profiles (GET + safe self-restoring PATCH round-trip)
await check('Profiles: all 5 actors read own profile; self rename round-trip persists & restores', async () => {
  const other = await privateRead('/profiles/me', tokens.outsider);
  const profile = await privateRead('/profiles/me', tokens.renter);
  assert.ok(other.id && profile.id && other.id !== profile.id);
  isolated.add('GET /api/v1/profiles/me');
  let renterName = '';
  for (const role of Object.keys(tokens)) {
    const res = await call('GET', '/profiles/me', tokens[role]);
    assert.equal(res.status, 200, `${role} /profiles/me`);
    assertNoStore(res, `${role} /profiles/me`);
    if (role === 'renter') renterName = (await res.json()).full_name;
  }
  recordSuccess('GET /api/v1/profiles/me');

  assert.ok(typeof renterName === 'string' && renterName.trim(), 'Missing renter full_name');
  const temporaryName = renterName === 'Profile Check' ? 'Rename Check' : 'Profile Check';
  async function renameAndVerify(fullName) {
    const response = await call('PATCH', '/profiles/me', tokens.renter, { fullName });
    assert.equal(response.status, 200, 'PATCH /profiles/me');
    assertNoStore(response, 'PATCH /profiles/me');
    const saved = await call('GET', '/profiles/me', tokens.renter);
    assert.equal(saved.status, 200, 'Read back renter profile');
    assert.ok((await saved.json()).full_name === fullName, 'Profile name did not persist');
  }
  try {
    await renameAndVerify(temporaryName);
    assert.deepEqual(await privateRead('/profiles/me', tokens.outsider), other);
    isolated.add('PATCH /api/v1/profiles/me');
  } finally {
    await renameAndVerify(renterName);
  }
  recordSuccess('PATCH /api/v1/profiles/me');
});

// 3. Owner Properties, Specs, Disposable Draft Lifecycle & Public Persistence
let ownerPropertyId;
await check('Properties/mine, Drafts & Specs: owner CRUD + specs persist into public search/detail; outsider & invalid inputs rejected', async () => {
  const ownerList = await call('GET', '/properties/mine', tokens.owner);
  assert.equal(ownerList.status, 200);
  assertNoStore(ownerList, 'GET /properties/mine');
  const { items } = await ownerList.json();
  assert.ok(Array.isArray(items) && items.length >= 12, 'Expected seeded owner listings');
  const publishedOwnerItem = items.find((p) => p.status === 'available') ?? items[0];
  ownerPropertyId = publishedOwnerItem.id;
  recordSuccess('GET /api/v1/properties/mine');

  const outsiderList = await call('GET', '/properties/mine', tokens.outsider);
  assert.equal(outsiderList.status, 200);
  assert.ok(
    !(await outsiderList.json()).items.some((p) => p.id === ownerPropertyId),
    'Outsider must not see owner listing in /properties/mine',
  );
  recordDenied('GET /api/v1/properties/mine');

  for (const [suffix, opPath] of [
    ['', '/api/v1/properties/mine/{id}'],
    ['/discovery', '/api/v1/properties/mine/{id}/discovery'],
    ['/photos', '/api/v1/properties/mine/{propertyId}/photos'],
    ['/specs', '/api/v1/properties/mine/{id}/specs'],
  ]) {
    const ok = await call('GET', `/properties/mine/${ownerPropertyId}${suffix}`, tokens.owner);
    assert.equal(ok.status, 200, `owner /properties/mine/:id${suffix}`);
    assertNoStore(ok, `owner /properties/mine/:id${suffix}`);
    recordSuccess(`GET ${opPath}`);

    const denied = await call('GET', `/properties/mine/${ownerPropertyId}${suffix}`, tokens.outsider);
    assertDenied(denied, `outsider /properties/mine/:id${suffix}`);
    recordDenied(`GET ${opPath}`);
  }

  // Distinct live 401 (unauthenticated & invalid Bearer) vs 400 (invalid input) vs 404 (outsider) on /specs
  assert.equal(
    (await call('GET', `/properties/mine/${ownerPropertyId}/specs`, null)).status,
    401,
    'Anonymous GET /specs must return 401',
  );
  assert.equal(
    (await call('GET', `/properties/mine/${ownerPropertyId}/specs`, 'not-a-jwt')).status,
    401,
    'Invalid Bearer GET /specs must return 401',
  );
  recordUnauth('GET /api/v1/properties/mine/{id}/specs');

  assert.equal(
    (await call('PUT', `/properties/mine/${ownerPropertyId}/specs`, tokens.owner, {
      areaSqm: 5,
      propertyType: 'castle',
    })).status,
    400,
    'Invalid specs must return 400',
  );
  recordInvalid('PUT /api/v1/properties/mine/{id}/specs');

  assertDenied(
    await call('PUT', `/properties/mine/${ownerPropertyId}/specs`, tokens.outsider, {
      bedrooms: 2,
      bathrooms: 1,
      areaSqm: 110,
      propertyType: 'apartment',
    }),
    'outsider PUT /properties/mine/:id/specs',
  );
  recordDenied('PUT /api/v1/properties/mine/{id}/specs');

  // Verify live owner spec save -> public detail + public search persistence -> clean restore
  const origSpecs = await (
    await call('GET', `/properties/mine/${ownerPropertyId}/specs`, tokens.owner)
  ).json();
  try {
    const putOk = await call('PUT', `/properties/mine/${ownerPropertyId}/specs`, tokens.owner, {
      bedrooms: 4,
      bathrooms: 3,
      areaSqm: 175,
      propertyType: 'duplex',
    });
    assert.equal(putOk.status, 204, 'owner PUT /properties/mine/:id/specs');
    recordSuccess('PUT /api/v1/properties/mine/{id}/specs');

    const pubDetail = await (
      await call('GET', `/properties/${ownerPropertyId}`, null)
    ).json();
    assert.equal(pubDetail.bedrooms, 4);
    assert.equal(pubDetail.bathrooms, 3);
    assert.equal(pubDetail.areaSqm, 175);
    assert.equal(pubDetail.propertyType, 'duplex');

    const filtered = await (
      await call(
        'GET',
        '/properties?minBedrooms=4&minBathrooms=3&minAreaSqm=170&maxAreaSqm=180&propertyType=duplex',
        null,
      )
    ).json();
    assert.ok(
      filtered.items.some((p) => p.id === ownerPropertyId),
      'Persisted owner specs must match public search filters',
    );
  } finally {
    const restoreRes = await call(
      'PUT',
      `/properties/mine/${ownerPropertyId}/specs`,
      tokens.owner,
      origSpecs,
    );
    assert.equal(restoreRes.status, 204, 'restore original owner specs');
  }

  // Disposable owner draft lifecycle (create -> read -> replace -> archive in finally) with outsider denials
  let draftId;
  try {
    const created = await call('POST', '/properties', tokens.owner, {
      title: 'Disposable Permission Check Draft',
      city: 'Amman',
      addressLine: 'Private Fixture Street 99',
      description: 'Temporary verification draft',
      listingPurpose: 'rent',
      monthlyRentJod: '350.000',
      salePriceJod: null,
    });
    assert.equal(created.status, 201, 'owner POST /properties');
    draftId = (await created.json()).id;
    recordSuccess('POST /api/v1/properties');

    // Outsider (tenant role) cannot create a draft
    assertDenied(
      await call('POST', '/properties', tokens.outsider, {
        title: 'Unauthorized Tenant Draft',
        city: 'Amman',
        addressLine: 'Private St',
        listingPurpose: 'rent',
        monthlyRentJod: '300.000',
        salePriceJod: null,
      }),
      'outsider POST /properties',
    );
    recordDenied('POST /api/v1/properties');

    const readDraft = await call('GET', `/properties/drafts/${draftId}`, tokens.owner);
    assert.equal(readDraft.status, 200, 'owner GET /properties/drafts/:id');
    assertNoStore(readDraft, 'GET /properties/drafts/:id');
    recordSuccess('GET /api/v1/properties/drafts/{id}');
    assertDenied(
      await call('GET', `/properties/drafts/${draftId}`, tokens.outsider),
      'outsider GET /properties/drafts/:id',
    );
    recordDenied('GET /api/v1/properties/drafts/{id}');

    const replaceDraft = await call('PUT', `/properties/drafts/${draftId}`, tokens.owner, {
      title: 'Disposable Permission Check Draft Updated',
      city: 'Amman',
      addressLine: 'Private Fixture Street 99',
      description: 'Updated temp draft',
      listingPurpose: 'rent',
      monthlyRentJod: '360.000',
      salePriceJod: null,
    });
    assert.equal(replaceDraft.status, 200, 'owner PUT /properties/drafts/:id');
    recordSuccess('PUT /api/v1/properties/drafts/{id}');
    assertDenied(
      await call('PUT', `/properties/drafts/${draftId}`, tokens.outsider, {
        title: 'Tampered',
        city: 'Amman',
        addressLine: 'Tampered',
        listingPurpose: 'rent',
        monthlyRentJod: '100.000',
        salePriceJod: null,
      }),
      'outsider PUT /properties/drafts/:id',
    );
    recordDenied('PUT /api/v1/properties/drafts/{id}');

    assertDenied(
      await call('POST', `/properties/drafts/${draftId}/publish`, tokens.outsider),
      'outsider POST /properties/drafts/:id/publish',
    );
    recordDenied('POST /api/v1/properties/drafts/{id}/publish');
  } finally {
    if (draftId) {
      const arch = await call('POST', `/properties/mine/${draftId}/archive`, tokens.owner);
      assert.equal(arch.status, 204, 'owner archive disposable draft');
      recordSuccess('POST /api/v1/properties/mine/{id}/archive');
    }
  }

  // Additional outsider write denials on owner listing & gallery operations
  const dummyPhotoId = '00000000-0000-4000-8000-000000000088';
  const idem = { 'Idempotency-Key': randomUUID() };
  assertDenied(
    await call('POST', `/properties/mine/${ownerPropertyId}/archive`, tokens.outsider),
    'outsider POST /properties/mine/:id/archive',
  );
  recordDenied('POST /api/v1/properties/mine/{id}/archive');
  assertDenied(
    await call('POST', `/properties/mine/${ownerPropertyId}/mark-rented`, tokens.outsider),
    'outsider POST /properties/mine/:id/mark-rented',
  );
  recordDenied('POST /api/v1/properties/mine/{id}/mark-rented');
  assertDenied(
    await call('PUT', `/properties/mine/${ownerPropertyId}/discovery`, tokens.outsider, {
      neighborhood: 'Abdoun',
      amenities: [],
    }),
    'outsider PUT /properties/mine/:id/discovery',
  );
  recordDenied('PUT /api/v1/properties/mine/{id}/discovery');
  assertDenied(
    await call('POST', `/properties/mine/${ownerPropertyId}/photo-uploads`, tokens.outsider, {
      contentType: 'image/jpeg',
    }, idem),
    'outsider POST /properties/mine/:id/photo-uploads',
  );
  recordDenied('POST /api/v1/properties/mine/{propertyId}/photo-uploads');
  assertDenied(
    await call('DELETE', `/properties/mine/${ownerPropertyId}/photos/${dummyPhotoId}`, tokens.outsider),
    'outsider DELETE /properties/mine/:id/photos/:photoId',
  );
  recordDenied('DELETE /api/v1/properties/mine/{propertyId}/photos/{photoId}');
  assertDenied(
    await call('PUT', `/properties/mine/${ownerPropertyId}/photos/${dummyPhotoId}/caption`, tokens.outsider, {
      caption: 'unauthorized',
    }),
    'outsider PUT /properties/mine/:id/photos/:photoId/caption',
  );
  recordDenied('PUT /api/v1/properties/mine/{propertyId}/photos/{photoId}/caption');
});

// Use only the newly published fixture, never a pre-existing saved rental.
async function checkFavorites(favoriteId) {
  const favList = await call('GET', '/favorites', tokens.renter);
  assert.equal(favList.status, 200);
  assertNoStore(favList, 'GET /favorites');
  recordSuccess('GET /api/v1/favorites');

  const colList = await call('GET', '/favorites/collections', tokens.renter);
  assert.equal(colList.status, 200);
  assertNoStore(colList, 'GET /favorites/collections');
  recordSuccess('GET /api/v1/favorites/collections');

  const collectionId = randomUUID();
  try {
    assert.equal((await call('PUT', `/favorites/${favoriteId}`, tokens.renter)).status, 204);
    recordSuccess('PUT /api/v1/favorites/{id}');
    assert.equal(await visible('/favorites', tokens.renter, favoriteId), true);
    assert.equal(await visible('/favorites', tokens.outsider, favoriteId), false);
    isolated.add('PUT /api/v1/favorites/{id}');
    await isolatedList('/favorites', tokens.renter, favoriteId);
    assert.equal(
      (await call('PUT', `/favorites/collections/${collectionId}`, tokens.renter, {
        name: 'Permission Matrix Temp',
      })).status,
      204,
    );
    recordSuccess('PUT /api/v1/favorites/collections/{id}');
    await isolatedList('/favorites/collections', tokens.renter, collectionId);

    assert.equal(
      (await call('PUT', `/favorites/collections/${collectionId}/listings/${favoriteId}`, tokens.renter)).status,
      204,
    );
    recordSuccess('PUT /api/v1/favorites/collections/{id}/listings/{propertyId}');

    const readCol = await call('GET', `/favorites/collections/${collectionId}/listings`, tokens.renter);
    assert.equal(readCol.status, 200);
    assertNoStore(readCol, 'GET /favorites/collections/:id/listings');
    recordSuccess('GET /api/v1/favorites/collections/{id}/listings');

    assertDenied(
      await call('GET', `/favorites/collections/${collectionId}/listings`, tokens.outsider),
      'outsider GET /favorites/collections/:id/listings',
    );
    recordDenied('GET /api/v1/favorites/collections/{id}/listings');
    assertDenied(
      await call('PUT', `/favorites/collections/${collectionId}/listings/${favoriteId}`, tokens.outsider),
      'outsider PUT /favorites/collections/:id/listings/:propertyId',
    );
    recordDenied('PUT /api/v1/favorites/collections/{id}/listings/{propertyId}');
    assertDenied(
      await call(
        'DELETE',
        `/favorites/collections/${collectionId}/listings/${favoriteId}`,
        tokens.outsider,
      ),
      'outsider DELETE /favorites/collections/:id/listings/:propertyId',
    );
    recordDenied('DELETE /api/v1/favorites/collections/{id}/listings/{propertyId}');
    // Composite-key (profile_id, id) isolation: outsider PUT with same UUID must not mutate renter's row
    const outPutCol = await call('PUT', `/favorites/collections/${collectionId}`, tokens.outsider, {
      name: 'Outsider Isolated Collection',
    });
    assert.equal(outPutCol.status, 204, 'outsider PUT own namespace collection');
    try {
      const renterColsAfter = await (await call('GET', '/favorites/collections', tokens.renter)).json();
      const renterCol = (renterColsAfter.items ?? []).find((c) => c.id === collectionId);
      assert.equal(renterCol?.name, 'Permission Matrix Temp', 'Renter collection name must remain untouched');
      recordDenied('PUT /api/v1/favorites/collections/{id}');
    } finally {
      await call('DELETE', `/favorites/collections/${collectionId}`, tokens.outsider);
    }
    const outDelCol = await call('DELETE', `/favorites/collections/${collectionId}`, tokens.outsider);
    assert.ok(outDelCol.status === 204 || outDelCol.status === 403 || outDelCol.status === 404);
    const stillThere = await call('GET', `/favorites/collections/${collectionId}/listings`, tokens.renter);
    assert.equal(stillThere.status, 200);
    assert.ok(((await stillThere.json()).items ?? []).some((p) => p.id === favoriteId));
    recordDenied('DELETE /api/v1/favorites/collections/{id}');
  } finally {
    const d1 = await call(
      'DELETE',
      `/favorites/collections/${collectionId}/listings/${favoriteId}`,
      tokens.renter,
    );
    assert.equal(d1.status, 204, 'DELETE collection listing');
    recordSuccess('DELETE /api/v1/favorites/collections/{id}/listings/{propertyId}');
    const d2 = await call('DELETE', `/favorites/collections/${collectionId}`, tokens.renter);
    assert.equal(d2.status, 204, 'DELETE collection');
    recordSuccess('DELETE /api/v1/favorites/collections/{id}');
    const shared = '/favorites/' + favoriteId;
    assert.equal((await call('PUT', shared, tokens.outsider)).status, 204);
    try {
      assert.equal(await visible('/favorites', tokens.outsider, favoriteId), true);
      const d3 = await call('DELETE', shared, tokens.renter);
      assert.equal(d3.status, 204, 'DELETE favorite');
      assert.equal(await visible('/favorites', tokens.renter, favoriteId), false);
      assert.equal(await visible('/favorites', tokens.outsider, favoriteId), true);
      isolated.add('DELETE /api/v1/favorites/{id}');
      recordSuccess('DELETE /api/v1/favorites/{id}');
    } finally {
      assert.equal((await call('DELETE', shared, tokens.outsider)).status, 204);
    }
  }
}

// 5. Saved Searches
await check('Saved Searches: renter round-trip save/alerts/delete; outsider denied', async () => {
  const listRes = await call('GET', '/saved-searches', tokens.renter);
  assert.equal(listRes.status, 200);
  assertNoStore(listRes, 'GET /saved-searches');
  recordSuccess('GET /api/v1/saved-searches');

  const searchId = randomUUID();
  try {
    assert.equal(
      (await call('PUT', `/saved-searches/${searchId}`, tokens.renter, {
        name: 'Permission Matrix Temp Search',
        city: 'Amman',
        purpose: 'rent',
        maxPriceJod: '400.000',
      })).status,
      204,
    );
    recordSuccess('PUT /api/v1/saved-searches/{id}');

    assert.equal(
      (await call('PUT', `/saved-searches/${searchId}/alerts`, tokens.renter, { enabled: false })).status,
      204,
    );
    recordSuccess('PUT /api/v1/saved-searches/{id}/alerts');

    // Composite-key (profile_id, id) isolation: outsider PUT with same UUID must not mutate renter's saved search
    const outPutSearch = await call('PUT', `/saved-searches/${searchId}`, tokens.outsider, {
      name: 'Outsider Isolated Search',
      city: 'Irbid',
      purpose: 'rent',
      maxPriceJod: '250.000',
    });
    assert.equal(outPutSearch.status, 204, 'outsider PUT own namespace saved search');
    try {
      const renterSearchesAfter = await (await call('GET', '/saved-searches', tokens.renter)).json();
      const renterSearch = (renterSearchesAfter.items ?? []).find((s) => s.id === searchId);
      assert.equal(
        renterSearch?.name,
        'Permission Matrix Temp Search',
        'Renter saved search must remain untouched',
      );
      recordDenied('PUT /api/v1/saved-searches/{id}');
    } finally {
      await call('DELETE', `/saved-searches/${searchId}`, tokens.outsider);
    }

    assertDenied(
      await call('PUT', `/saved-searches/${searchId}/alerts`, tokens.outsider, { enabled: true }),
      'outsider PUT /saved-searches/:id/alerts',
    );
    recordDenied('PUT /api/v1/saved-searches/{id}/alerts');

    const outDel = await call('DELETE', `/saved-searches/${searchId}`, tokens.outsider);
    assert.ok(outDel.status === 204 || outDel.status === 403 || outDel.status === 404);
    const afterList = await call('GET', '/saved-searches', tokens.renter);
    assert.ok(((await afterList.json()).items ?? []).some((s) => s.id === searchId));
    recordDenied('DELETE /api/v1/saved-searches/{id}');
  } finally {
    await isolatedList('/saved-searches', tokens.renter, searchId);
  const dSearch = await call('DELETE', `/saved-searches/${searchId}`, tokens.renter);
    assert.equal(dSearch.status, 204, 'DELETE saved search');
    recordSuccess('DELETE /api/v1/saved-searches/{id}');
  }
});

// 6. Conversations, Messages & Viewings
let conversationId;
let viewingId;
await check('Conversations/Messages/Viewings: participants read with no-store; outsider denied reads & writes', async () => {
  const renterConvs = await call('GET', '/conversations', tokens.renter);
  assert.equal(renterConvs.status, 200);
  assertNoStore(renterConvs, 'GET /conversations');
  const { items } = await renterConvs.json();
  assert.ok(Array.isArray(items) && items.length >= 1);
  conversationId = items[0].id;
  await isolatedList('/conversations', tokens.renter, conversationId);
  recordSuccess('GET /api/v1/conversations');

  for (const [path, op] of [
    [`/conversations/${conversationId}`, 'GET /api/v1/conversations/{id}'],
    [`/conversations/${conversationId}/messages`, 'GET /api/v1/conversations/{id}/messages'],
    [`/viewings/conversation/${conversationId}`, 'GET /api/v1/viewings/conversation/{id}'],
  ]) {
    const rOk = await call('GET', path, tokens.renter);
    assert.equal(rOk.status, 200, `renter ${path}`);
    assertNoStore(rOk, `renter ${path}`);
    if (path.startsWith('/viewings/conversation/')) {
      const vData = await rOk.json();
      if (Array.isArray(vData.items) && vData.items.length > 0) viewingId = vData.items[0].id;
    }
    assert.equal((await call('GET', path, tokens.owner)).status, 200);
    recordSuccess(op);
    assertDenied(await call('GET', path, tokens.outsider), `outsider ${path}`);
    recordDenied(op);
  }

  // Scan all renter conversations to locate any existing viewing appointment
  if (!viewingId) {
    for (const conv of items.slice(1)) {
      const vRes = await call('GET', `/viewings/conversation/${conv.id}`, tokens.renter);
      if (vRes.status === 200) {
        const vData = await vRes.json();
        if (Array.isArray(vData.items) && vData.items.length > 0) {
          viewingId = vData.items[0].id;
          break;
        }
      }
    }
  }

  const dummyViewingId = '00000000-0000-4000-8000-000000000077';
  if (viewingId) {
    const vOk = await call('GET', `/viewings/${viewingId}`, tokens.renter);
    assert.equal(vOk.status, 200);
    assertNoStore(vOk, 'GET /viewings/:id');
    recordSuccess('GET /api/v1/viewings/{id}');
    assertDenied(await call('GET', `/viewings/${viewingId}`, tokens.outsider), 'outsider GET /viewings/:id');
    recordDenied('GET /api/v1/viewings/{id}');
  } else {
    assertDenied(await call('GET', `/viewings/${dummyViewingId}`, tokens.outsider), 'outsider GET /viewings/:id');
    recordDenied('GET /api/v1/viewings/{id}');
  }

  assertDenied(
    await call('POST', `/conversations/${conversationId}/messages`, tokens.outsider, { body: 'unauthorized' }, { 'Idempotency-Key': randomUUID() }),
    'outsider POST /conversations/:id/messages',
  );
  recordDenied('POST /api/v1/conversations/{id}/messages');
  assertDenied(
    await call('POST', '/viewings', tokens.outsider, { conversationId, startsAt: '2027-03-01T10:00:00.000Z', durationMinutes: 30 }, { 'Idempotency-Key': randomUUID() }),
    'outsider POST /viewings',
  );
  recordDenied('POST /api/v1/viewings');
  assertDenied(
    await call('POST', `/viewings/${viewingId ?? dummyViewingId}/confirm`, tokens.outsider),
    'outsider POST /viewings/:id/confirm',
  );
  recordDenied('POST /api/v1/viewings/{id}/{action}');
});

// 7. Offers
let offerId;
await check('Offers: participants read detail with no-store; outsider denied read, counter & decide', async () => {
  const renterOffers = await call('GET', '/offers', tokens.renter);
  assert.equal(renterOffers.status, 200);
  assertNoStore(renterOffers, 'GET /offers');
  const { items } = await renterOffers.json();
  assert.ok(Array.isArray(items) && items.length >= 1);
  offerId = items[0].id;
  await isolatedList('/offers', tokens.renter, offerId);
  recordSuccess('GET /api/v1/offers');

  const rOffer = await call('GET', `/offers/${offerId}`, tokens.renter);
  assert.equal(rOffer.status, 200);
  assertNoStore(rOffer, 'GET /offers/:id');
  assert.equal((await call('GET', `/offers/${offerId}`, tokens.owner)).status, 200);
  recordSuccess('GET /api/v1/offers/{id}');
  assertDenied(await call('GET', `/offers/${offerId}`, tokens.outsider), 'outsider GET /offers/:id');
  recordDenied('GET /api/v1/offers/{id}');

  assertDenied(
    await call('POST', `/offers/${offerId}/counter`, tokens.outsider, {
      expectedRevision: 1,
      monthlyRentJod: '300.000',
      startsOn: '2027-02-01',
      endsOn: '2027-08-01',
    }, { 'Idempotency-Key': randomUUID() }),
    'outsider POST /offers/:id/counter',
  );
  recordDenied('POST /api/v1/offers/{id}/counter');
  assertDenied(
    await call('POST', `/offers/${offerId}/accept`, tokens.outsider, { expectedRevision: 1 }, { 'Idempotency-Key': randomUUID() }),
    'outsider POST /offers/:id/accept',
  );
  recordDenied('POST /api/v1/offers/{id}/{action}');
});

// 8. Contracts, Reviews, Simulated Signing, PDF, Property History & Renewal
let contractId;
let versionId;
await check('Contracts, Reviews, Simulated Signing, Property History & Renewal: participants allowed; outsider/staff/appeal denied', async () => {
  const renterContracts = await call('GET', '/contracts', tokens.renter);
  assert.equal(renterContracts.status, 200);
  assertNoStore(renterContracts, 'GET /contracts');
  const { items } = await renterContracts.json();
  assert.ok(Array.isArray(items) && items.length >= 1);
  const active = items.find((c) => c.status === 'active') ?? items[0];
  contractId = active.id;
  await isolatedList('/contracts', tokens.renter, contractId);
  recordSuccess('GET /api/v1/contracts');

  const detailRes = await call('GET', `/contracts/${contractId}`, tokens.renter);
  assert.equal(detailRes.status, 200);
  assertNoStore(detailRes, 'GET /contracts/:id');
  const detail = await detailRes.json();
  versionId = detail.currentVersion?.id ?? detail.versions?.at(-1)?.id;
  assert.equal((await call('GET', `/contracts/${contractId}`, tokens.owner)).status, 200);
  recordSuccess('GET /api/v1/contracts/{id}');
  assertDenied(await call('GET', `/contracts/${contractId}`, tokens.outsider), 'outsider GET /contracts/:id');
  recordDenied('GET /api/v1/contracts/{id}');

  // Property History strict redaction + 401 vs 403/404 separation
  assert.equal(
    (await call('GET', `/contracts/${contractId}/property-history`, null)).status,
    401,
  );
  recordUnauth('GET /api/v1/contracts/{id}/property-history');
  const phRes = await call('GET', `/contracts/${contractId}/property-history`, tokens.renter);
  assert.equal(phRes.status, 200);
  assertNoStore(phRes, 'GET /contracts/:id/property-history');
  for (const ev of (await phRes.json()).items) {
    assert.deepEqual(Object.keys(ev).sort(), ['kind', 'recordedAt']);
  }
  assert.equal((await call('GET', `/contracts/${contractId}/property-history`, tokens.owner)).status, 200);
  recordSuccess('GET /api/v1/contracts/{id}/property-history');
  assertDenied(await call('GET', `/contracts/${contractId}/property-history`, tokens.outsider), 'outsider property-history');
  assertDenied(await call('GET', `/contracts/${contractId}/property-history`, tokens.reviewer), 'reviewer property-history');
  assertDenied(await call('GET', `/contracts/${contractId}/property-history`, tokens.appeal), 'appeal property-history');
  recordDenied('GET /api/v1/contracts/{id}/property-history');

  const renRes = await call('GET', `/contracts/${contractId}/renewal`, tokens.renter);
  assert.equal(renRes.status, 200);
  assertNoStore(renRes, 'GET /contracts/:id/renewal');
  recordSuccess('GET /api/v1/contracts/{id}/renewal');
  assertDenied(await call('GET', `/contracts/${contractId}/renewal`, tokens.outsider), 'outsider renewal');
  recordDenied('GET /api/v1/contracts/{id}/renewal');

  const dummyId = '00000000-0000-4000-8000-000000000099';
  assertDenied(
    await call('POST', `/contracts/${contractId}/versions`, tokens.outsider, {
      expectedVersionId: versionId ?? dummyId,
      monthlyRentJod: '300.000',
      startsOn: '2027-02-01',
      endsOn: '2027-08-01',
    }, { 'Idempotency-Key': randomUUID() }),
    'outsider POST /contracts/:id/versions',
  );
  recordDenied('POST /api/v1/contracts/{id}/versions');

  if (versionId) {
    const revRes = await call('GET', `/contracts/${contractId}/versions/${versionId}/reviews`, tokens.renter);
    assert.equal(revRes.status, 200);
    assertNoStore(revRes, 'GET version reviews');
    recordSuccess('GET /api/v1/contracts/{id}/versions/{versionId}/reviews');
    assertDenied(await call('GET', `/contracts/${contractId}/versions/${versionId}/reviews`, tokens.outsider), 'outsider GET reviews');
    recordDenied('GET /api/v1/contracts/{id}/versions/{versionId}/reviews');

    const sigRes = await call('GET', `/contracts/${contractId}/versions/${versionId}/signing`, tokens.renter);
    assert.equal(sigRes.status, 200);
    assertNoStore(sigRes, 'GET signing');
    recordSuccess('GET /api/v1/contracts/{id}/versions/{versionId}/signing');
    assertDenied(await call('GET', `/contracts/${contractId}/versions/${versionId}/signing`, tokens.outsider), 'outsider GET signing');
    recordDenied('GET /api/v1/contracts/{id}/versions/{versionId}/signing');

    const pdfRes = await call('GET', `/contracts/${contractId}/versions/${versionId}/document/content`, tokens.renter);
    if (pdfRes.status === 200) {
      assertNoStore(pdfRes, 'GET document/content');
      assert.ok((pdfRes.headers.get('content-type') ?? '').includes('application/pdf'));
      recordSuccess('GET /api/v1/contracts/{id}/versions/{versionId}/document/content');
      assertDenied(
        await call('GET', `/contracts/${contractId}/versions/${versionId}/document/content`, tokens.outsider),
        'outsider GET document/content',
      );
      recordDenied('GET /api/v1/contracts/{id}/versions/{versionId}/document/content');
    }

    assertDenied(
      await call('POST', `/contracts/${contractId}/versions/${versionId}/reviews`, tokens.outsider, { decision: 'approved' }),
      'outsider POST version reviews',
    );
    recordDenied('POST /api/v1/contracts/{id}/versions/{versionId}/reviews');

    assertDenied(
      await call('POST', `/contracts/${contractId}/versions/${versionId}/signing/challenges`, tokens.outsider, {
        expectedSha256: 'a'.repeat(64),
      }),
      'outsider POST signing/challenges',
    );
    recordDenied('POST /api/v1/contracts/{id}/versions/{versionId}/signing/challenges');
  }
});

// 9. Tenancy Operations (Inspections, Maintenance, Rent & Deposit Ledger)
await check('Tenancy Operations: participants allowed; outsider denied reads & writes', async () => {
  const inspList = await call('GET', `/inspections?contractId=${contractId}`, tokens.renter);
  assert.equal(inspList.status, 200);
  assertNoStore(inspList, 'GET /inspections');
  const inspItems = (await inspList.json()).items ?? [];
  recordSuccess('GET /api/v1/inspections');
  const outInsp = await call('GET', `/inspections?contractId=${contractId}`, tokens.outsider);
  if (outInsp.status === 200) assert.equal((await outInsp.json()).items.length, 0);
  else assertDenied(outInsp, 'outsider GET /inspections');
  recordDenied('GET /api/v1/inspections');
  if (inspItems.length > 0) {
    const iid = inspItems[0].id;
    for (const [p, op] of [
      [`/inspections/${iid}`, 'GET /api/v1/inspections/{id}'],
      [`/inspections/${iid}/review`, 'GET /api/v1/inspections/{id}/review'],
      [`/inspections/${iid}/photos`, 'GET /api/v1/inspections/{id}/photos'],
    ]) {
      const ok = await call('GET', p, tokens.renter);
      assert.equal(ok.status, 200);
      assertNoStore(ok, p);
      recordSuccess(op);
      assertDenied(await call('GET', p, tokens.outsider), `outsider ${p}`);
      recordDenied(op);
    }
  }

  const maintList = await call('GET', `/maintenance?contractId=${contractId}`, tokens.renter);
  assert.equal(maintList.status, 200);
  assertNoStore(maintList, 'GET /maintenance');
  const maintItems = (await maintList.json()).items ?? [];
  recordSuccess('GET /api/v1/maintenance');
  const outMaint = await call('GET', `/maintenance?contractId=${contractId}`, tokens.outsider);
  if (outMaint.status === 200) assert.equal((await outMaint.json()).items.length, 0);
  else assertDenied(outMaint, 'outsider GET /maintenance');
  recordDenied('GET /api/v1/maintenance');
  if (maintItems.length > 0) {
    const mid = maintItems[0].id;
    for (const [p, op] of [
      [`/maintenance/${mid}`, 'GET /api/v1/maintenance/{id}'],
      [`/maintenance/${mid}/assignment`, 'GET /api/v1/maintenance/{id}/assignment'],
      [`/maintenance/${mid}/photos`, 'GET /api/v1/maintenance/{id}/photos'],
    ]) {
      const ok = await call('GET', p, tokens.renter);
      assert.equal(ok.status, 200);
      assertNoStore(ok, p);
      recordSuccess(op);
      assertDenied(await call('GET', p, tokens.outsider), `outsider ${p}`);
      recordDenied(op);
    }
  }

  const rentList = await call('GET', `/rent-ledger?contractId=${contractId}`, tokens.renter);
  assert.equal(rentList.status, 200);
  assertNoStore(rentList, 'GET /rent-ledger');
  const rentItems = (await rentList.json()).items ?? [];
  recordSuccess('GET /api/v1/rent-ledger');
  const outRent = await call('GET', `/rent-ledger?contractId=${contractId}`, tokens.outsider);
  if (outRent.status === 200) assert.equal((await outRent.json()).items.length, 0);
  else assertDenied(outRent, 'outsider GET /rent-ledger');
  recordDenied('GET /api/v1/rent-ledger');
  if (rentItems.length > 0) {
    const rid = rentItems[0].id;
    const rOk = await call('GET', `/rent-ledger/${rid}`, tokens.renter);
    assert.equal(rOk.status, 200);
    assertNoStore(rOk, 'GET /rent-ledger/:id');
    recordSuccess('GET /api/v1/rent-ledger/{id}');
    assertDenied(await call('GET', `/rent-ledger/${rid}`, tokens.outsider), 'outsider GET /rent-ledger/:id');
    recordDenied('GET /api/v1/rent-ledger/{id}');
    assertDenied(
      await call('POST', `/rent-ledger/${rid}/reconcile`, tokens.outsider, undefined, { 'Idempotency-Key': randomUUID() }),
      'outsider POST /rent-ledger/:id/reconcile',
    );
    recordDenied('POST /api/v1/rent-ledger/{id}/reconcile');
  }

  const depRes = await call('GET', `/deposit-ledger/${contractId}`, tokens.renter);
  assert.equal(depRes.status, 200);
  assertNoStore(depRes, 'GET /deposit-ledger/:contractId');
  recordSuccess('GET /api/v1/deposit-ledger/{contractId}');
  assertDenied(await call('GET', `/deposit-ledger/${contractId}`, tokens.outsider), 'outsider GET /deposit-ledger');
  recordDenied('GET /api/v1/deposit-ledger/{contractId}');

  assertDenied(
    await call('POST', `/deposit-ledger/${contractId}/events`, tokens.outsider, {
      action: 'propose_hold',
      amountJod: '100.000',
    }, { 'Idempotency-Key': randomUUID() }),
    'outsider POST /deposit-ledger/:contractId/events',
  );
  recordDenied('POST /api/v1/deposit-ledger/{contractId}/events');
});

// 10. Notifications (incl. preferences round-trip), Reports & Staff Queues
await check('Notifications, Reports & Staff Queues: role boundaries enforced', async () => {
  const notifRes = await call('GET', '/notifications', tokens.renter);
  assert.equal(notifRes.status, 200);
  assertNoStore(notifRes, 'GET /notifications');
  await isolatedList('/notifications', tokens.renter, (await notifRes.json()).items[0]?.id);
  recordSuccess('GET /api/v1/notifications');

  const prefsRes = await call('GET', '/notifications/preferences', tokens.renter);
  assert.equal(prefsRes.status, 200);
  assertNoStore(prefsRes, 'GET /notifications/preferences');
  const devicePath = '/notifications/devices/' + randomUUID();
  const device = { token: randomUUID(), platform: 'android' };
  const route = '/api/v1/notifications/devices/{installationId}';
  try {
    assert.equal((await call('PUT', devicePath, tokens.renter, device)).status, 204);
    assert.equal((await call('DELETE', devicePath, tokens.outsider)).status, 204);
    const takeover = await call('PUT', devicePath, tokens.outsider, { ...device, token: randomUUID() });
    assert.equal(takeover.status, 409);
    assert.equal((await call('PUT', devicePath, tokens.renter, { ...device, token: randomUUID() })).status, 204);
    recordSuccess('PUT ' + route);
    isolated.add('PUT ' + route);
    isolated.add('DELETE ' + route);
  } finally {
    assert.equal((await call('DELETE', devicePath, tokens.renter)).status, 204);
  }
  assert.equal((await call('PUT', devicePath, tokens.outsider, device)).status, 204);
  assert.equal((await call('DELETE', devicePath, tokens.outsider)).status, 204);
  recordSuccess('DELETE ' + route);
  const origPrefs = await prefsRes.json();
  recordSuccess('GET /api/v1/notifications/preferences');

  const otherPrefs = await privateRead('/notifications/preferences', tokens.outsider);
  const changed = { ...origPrefs, paymentDueReminders: !origPrefs.paymentDueReminders };
  try {
    const write = await call('PUT', '/notifications/preferences', tokens.renter, changed);
    assert.equal(write.status, 200);
    assertNoStore(write, 'PUT /notifications/preferences');
    assert.deepEqual(await privateRead('/notifications/preferences', tokens.renter), changed);
    assert.deepEqual(await privateRead('/notifications/preferences', tokens.outsider), otherPrefs);
    isolated.add('PUT /api/v1/notifications/preferences');
    isolated.add('GET /api/v1/notifications/preferences');
  } finally {
    const restore = await call('PUT', '/notifications/preferences', tokens.renter, origPrefs);
    assert.equal(restore.status, 200);
    assert.deepEqual(await privateRead('/notifications/preferences', tokens.renter), origPrefs);
  }
  recordSuccess('PUT /api/v1/notifications/preferences');

  for (const path of ['/listing-reports', '/conversation-reports']) {
    const ok = await call('GET', path, tokens.renter);
    assert.equal(ok.status, 200);
    assertNoStore(ok, path);
    recordSuccess(`GET /api/v1${path}`);
  }

  const convAccessRev = await call('GET', '/conversation-reports/review-access', tokens.reviewer);
  assert.equal(convAccessRev.status, 200);
  assertNoStore(convAccessRev, '/conversation-reports/review-access');
  assert.equal((await convAccessRev.json()).allowed, true);
  assert.equal((await privateRead('/conversation-reports/review-access', tokens.outsider)).allowed, false);
  isolated.add('GET /api/v1/conversation-reports/review-access');
  recordSuccess('GET /api/v1/conversation-reports/review-access');

  const revAccess = await call('GET', '/moderation/listing-reports/access', tokens.reviewer);
  assert.equal(revAccess.status, 200);
  assertNoStore(revAccess, '/moderation/listing-reports/access');
  assert.equal((await revAccess.json()).allowed, true);
  assert.equal((await (await call('GET', '/moderation/listing-reports/access', tokens.appeal)).json()).allowed, true);
  assert.equal((await (await call('GET', '/moderation/listing-reports/access', tokens.outsider)).json()).allowed, false);
  isolated.add('GET /api/v1/moderation/listing-reports/access');
  recordSuccess('GET /api/v1/moderation/listing-reports/access');

  for (const path of [
    '/moderation/listing-reports',
    '/moderation/listing-report-appeals',
    '/moderation/listing-reports/false-listing-signals',
    '/conversation-reports/queue',
  ]) {
    const staffRes = await call('GET', path, tokens.reviewer);
    assert.equal(staffRes.status, 200, `reviewer ${path}`);
    assertNoStore(staffRes, `reviewer ${path}`);
    recordSuccess(`GET /api/v1${path}`);
    assertDenied(await call('GET', path, tokens.renter), `renter ${path}`);
    assertDenied(await call('GET', path, tokens.outsider), `outsider ${path}`);
    recordDenied(`GET /api/v1${path}`);
  }

  const dummyId = '00000000-0000-4000-8000-000000000099';
  assertDenied(
    await call('POST', `/moderation/listing-reports/${dummyId}/decision`, tokens.outsider, { decision: 'dismissed', rationale: 'unauthorized' }),
    'outsider listing-report decision',
  );
  recordDenied('POST /api/v1/moderation/listing-reports/{id}/decision');
  assertDenied(
    await call('POST', `/moderation/listing-report-appeals/${dummyId}/decision`, tokens.outsider, { decision: 'dismissal_confirmed', rationale: 'unauthorized' }),
    'outsider appeal decision',
  );
  recordDenied('POST /api/v1/moderation/listing-report-appeals/{reportId}/decision');
  assertDenied(
    await call('PUT', `/conversation-reports/queue/${dummyId}`, tokens.outsider, { decision: 'dismissed', rationale: 'unauthorized' }),
    'outsider conversation-report decision',
  );
  recordDenied('PUT /api/v1/conversation-reports/queue/{id}');
});

// 11. Local Identity & Ownership Simulations
await check('Simulated Identity & Ownership: self/owner access allowed; outsider & non-staff denied', async () => {
  const idMe = await call('GET', '/identity-checks/me', tokens.renter);
  assert.equal(idMe.status, 200);
  assertNoStore(idMe, 'GET /identity-checks/me');
  recordSuccess('GET /api/v1/identity-checks/me');

  const ownStatus = await call('GET', `/ownership-checks/listings/${ownerPropertyId}`, tokens.owner);
  assert.equal(ownStatus.status, 200);
  assertNoStore(ownStatus, 'GET /ownership-checks/listings/:id');
  recordSuccess('GET /api/v1/ownership-checks/listings/{id}');
  assertDenied(await call('GET', `/ownership-checks/listings/${ownerPropertyId}`, tokens.outsider), 'outsider ownership-checks');
  recordDenied('GET /api/v1/ownership-checks/listings/{id}');

  for (const path of ['/identity-checks/reviews', '/ownership-checks/reviews']) {
    const staffRes = await call('GET', path, tokens.reviewer);
    assert.equal(staffRes.status, 200);
    assertNoStore(staffRes, path);
    recordSuccess(`GET /api/v1${path}`);
    assertDenied(await call('GET', path, tokens.renter), `renter ${path}`);
    assertDenied(await call('GET', path, tokens.outsider), `outsider ${path}`);
    recordDenied(`GET /api/v1${path}`);
  }

  const dummyId = '00000000-0000-4000-8000-000000000099';
  assertDenied(await call('PUT', `/identity-checks/reviews/${dummyId}`, tokens.outsider, { decision: 'demo_approved' }), 'outsider identity-checks decision');
  recordDenied('PUT /api/v1/identity-checks/reviews/{id}');
  assertDenied(await call('PUT', `/ownership-checks/reviews/${dummyId}`, tokens.outsider, { decision: 'demo_approved' }), 'outsider ownership-checks decision');
  recordDenied('PUT /api/v1/ownership-checks/reviews/{id}');
});

// 12. AI Routes: Valuation & Legal Copilot
await check('AI Routes (Valuation & Legal Copilot): authenticated access with no-store', async () => {
  const areas = await utility('GET', '/valuation/areas');
  recordSuccess('GET /api/v1/valuation/areas');

  const sampleNeighborhood =
    areas.saleNeighborhoods?.[0] ?? areas.saleAreas?.[0]?.name ?? 'Khalda';
  await utility('POST', '/valuation/estimate', {
    mode: 'sale',
    neighborhood: sampleNeighborhood,
    bedrooms: 3,
    areaSqm: 140,
    condition: '1-5',
  });
  recordSuccess('POST /api/v1/valuation/estimate');

  await utility('POST', '/legal-copilot/ask', {
    question: 'Who handles routine rental repairs?',
    language: 'en',
  });
  recordSuccess('POST /api/v1/legal-copilot/ask');

  await utility('POST', '/sample-copilot/lookup', {
    question: 'What does the fictional sample say about deposits?',
    language: 'en',
  });
  recordSuccess('POST /api/v1/sample-copilot/lookup');
});

// Shared helpers for isolated disposable full-lifecycle coverage (never mutates
// any seeded listing, seeded user profile, or seeded contract).
const mailpitBase = (
  process.env.AJERNI_MAILPIT_URL ?? 'http://127.0.0.1:54324'
).replace(/\/+$/, '');
// Valid 1x1 RGB PNG (67 bytes) for live media upload/finalization/WebP checks.
const tinyPngBase64 =
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4z8AAAAMBAQDJ/pLvAAAAAElFTkSuQmCC';
const tinyPngBytes = Buffer.from(tinyPngBase64, 'base64');

async function uploadToQuarantine(bucket, objectPath, token) {
  const encodedPath = objectPath.split('/').map(encodeURIComponent).join('/');
  const res = await fetch(
    `${authBase}/storage/v1/object/${encodeURIComponent(bucket)}/${encodedPath}`,
    {
      method: 'POST',
      headers: {
        apikey: anonKey,
        authorization: `Bearer ${token}`,
        'content-type': 'image/png',
      },
      body: tinyPngBytes,
      redirect: 'error',
      signal: AbortSignal.timeout(8000),
    },
  );
  assert.equal(res.status, 200, `Quarantine upload failed for ${bucket}/${objectPath}: ${res.status}`);
}

async function snapshotMailpitIds() {
  const listRes = await fetch(`${mailpitBase}/api/v1/messages?limit=50`, {
    signal: AbortSignal.timeout(5000),
  });
  assert.equal(listRes.status, 200, 'Mailpit snapshot failed');
  const { messages } = await listRes.json();
  return new Set((messages ?? []).map((m) => m.ID));
}

function extractOtp(detail) {
  const candidates = [];
  if (detail.Text) candidates.push(detail.Text);
  if (detail.HTML) {
    candidates.push(
      detail.HTML.replace(/<style[\s\S]*?<\/style>/gi, ' ')
        .replace(/<script[\s\S]*?<\/script>/gi, ' ')
        .replace(/<[^>]+>/g, ' '),
    );
  }
  for (const text of candidates) {
    const labeled = text.match(/(?:code|otp|token|رمز)[^\d]{0,24}\b([0-9]{6})\b/i);
    if (labeled) return labeled[1];
    const standalone = text.match(/(?:^|[\s:])([0-9]{6})(?:[\s.,]|$)/m);
    if (standalone) return standalone[1];
  }
  return null;
}

async function fetchLatestMailpitDetail(recipientEmail, subjectMatch, excludeIds = new Set()) {
  for (let attempt = 0; attempt < 20; attempt++) {
    const listRes = await fetch(`${mailpitBase}/api/v1/messages?limit=50`, {
      signal: AbortSignal.timeout(5000),
    });
    assert.equal(listRes.status, 200, 'Mailpit list failed');
    const { messages } = await listRes.json();
    const hit = (messages ?? []).find(
      (m) =>
        !excludeIds.has(m.ID) &&
        (m.To ?? []).some(
          (t) => t.Address?.toLowerCase() === recipientEmail.toLowerCase(),
        ) && (!subjectMatch || (m.Subject ?? '').toLowerCase().includes(subjectMatch)),
    );
    if (hit) {
      const msgRes = await fetch(`${mailpitBase}/api/v1/message/${hit.ID}`, {
        signal: AbortSignal.timeout(5000),
      });
      assert.equal(msgRes.status, 200, 'Mailpit detail failed');
      return await msgRes.json();
    }
    await new Promise((r) => setTimeout(r, 250));
  }
  throw new Error(`No new Mailpit message found for ${recipientEmail} (${subjectMatch})`);
}

// 13. Disposable Fresh User: Profile Provisioning & Simulated Identity Review
await check('Disposable Fresh User: PUT /profiles/me & POST /identity-checks/me (+ reviewer approval)', async () => {
  const freshEmail = `matrix-${randomUUID().slice(0, 8)}@example.test`;
  const freshPassword = `Synthetic-${randomUUID().slice(0, 12)}!1`;
  const beforeSignupMailIds = await snapshotMailpitIds();

  const signup = await fetch(`${authBase}/auth/v1/signup`, {
    method: 'POST',
    headers: { apikey: anonKey, 'content-type': 'application/json' },
    body: JSON.stringify({ email: freshEmail, password: freshPassword }),
    redirect: 'error',
    signal: AbortSignal.timeout(8000),
  });
  assert.ok(signup.status === 200 || signup.status === 201, `Disposable signup failed: ${signup.status}`);
  const signupBody = await signup.json();
  let freshToken = signupBody.access_token;

  if (!freshToken) {
    const detail = await fetchLatestMailpitDetail(freshEmail, 'confirm', beforeSignupMailIds);
    const rawBody = `${detail.Text ?? ''}\n${detail.HTML ?? ''}`;
    const linkMatch = rawBody.match(/https?:\/\/[^\s"'<>]+verify[^\s"'<>]+/);
    const otpCode = extractOtp(detail);
    if (linkMatch) {
      const verifyLinkRes = await fetch(linkMatch[0].replace(/&amp;/g, '&'), {
        redirect: 'manual',
        signal: AbortSignal.timeout(8000),
      });
      assert.ok(
        verifyLinkRes.status >= 200 && verifyLinkRes.status < 400,
        `Signup confirmation link returned ${verifyLinkRes.status}`,
      );
    } else if (otpCode) {
      const verifyOtpRes = await fetch(`${authBase}/auth/v1/verify`, {
        method: 'POST',
        headers: { apikey: anonKey, 'content-type': 'application/json' },
        body: JSON.stringify({ email: freshEmail, token: otpCode, type: 'signup' }),
        signal: AbortSignal.timeout(8000),
      });
      assert.equal(verifyOtpRes.status, 200, `Signup OTP verify returned ${verifyOtpRes.status}`);
    } else {
      throw new Error('Neither confirmation link nor 6-digit OTP found in Mailpit signup email');
    }
    const login = await fetch(`${authBase}/auth/v1/token?grant_type=password`, {
      method: 'POST',
      headers: { apikey: anonKey, 'content-type': 'application/json' },
      body: JSON.stringify({ email: freshEmail, password: freshPassword }),
      redirect: 'error',
      signal: AbortSignal.timeout(8000),
    });
    assert.equal(login.status, 200, 'Fresh disposable sign-in failed');
    freshToken = (await login.json()).access_token;
  }

  const otherProfile = await privateRead('/profiles/me', tokens.outsider);
  const otherDetails = await privateRead('/profiles/me/details', tokens.outsider);
  const otherIdentity = await privateRead('/identity-checks/me', tokens.outsider);
  // PUT /profiles/me (self-provision)
  const prov = await call('PUT', '/profiles/me', freshToken, {
    fullName: 'Disposable Matrix Tenant',
  });
  assert.equal(prov.status, 200, 'PUT /profiles/me');
  assertNoStore(prov, 'PUT /profiles/me');
  recordSuccess('PUT /api/v1/profiles/me');
  const details = { fullName: 'Disposable Matrix Tenant', mobile: '', city: 'Amman' };
  for (const method of ['PUT', 'GET']) {
    const route = '/profiles/me/details';
    assert.equal((await call(method, route, null, method === 'PUT' ? details : undefined)).status, 401);
    const result = await call(method, route, freshToken, method === 'PUT' ? details : undefined);
    assert.equal(result.status, 200);
    assertNoStore(result, route);
    assert.deepEqual(await result.json(), details);
    recordSuccess(method + ' /api/v1' + route);
  }

  const ownProfile = await privateRead('/profiles/me', freshToken);
  assert.ok(ownProfile.id && ownProfile.id !== otherProfile.id);
  // This account was created above. Never replace an existing actor's avatar.
  const picture = '/profiles/me/picture';
  const mine = '/profiles/' + ownProfile.id + '/picture';
  const stranger = '/profiles/' + otherProfile.id + '/picture';
  const before = await call('GET', stranger, tokens.outsider);
  assert.ok([200, 404].includes(before.status));
  const unchanged = Buffer.from(await before.arrayBuffer());
  const assertOtherPictureUnchanged = async () => {
    const after = await call('GET', stranger, tokens.outsider);
    assert.equal(after.status, before.status);
    if (after.status === 200) assert.ok(unchanged.equals(Buffer.from(await after.arrayBuffer())));
  };
  const upload = await call('PUT', picture, freshToken, { contentType: 'image/png', image: tinyPngBase64 });
  assert.equal(upload.status, 200, 'Self picture upload');
  try {
    assertNoStore(upload, picture);
    assert.equal((await upload.json()).id, ownProfile.id);
    const download = await call('GET', mine, freshToken);
    assert.equal(download.status, 200);
    assertNoStore(download, mine);
    assert.equal(download.headers.get('content-type'), 'image/webp');
    assert.equal(download.headers.get('x-content-type-options'), 'nosniff');
    const bytes = Buffer.from(await download.arrayBuffer());
    assert.equal(bytes.toString('ascii', 8, 12), 'WEBP');
    const blocked = await call('GET', mine, tokens.outsider);
    assert.equal(blocked.status, 404, 'A stranger cannot read a private profile picture');
    assertNoStore(blocked, mine);
    await assertOtherPictureUnchanged();
    recordSuccess('GET /api/v1/profiles/{id}/picture');
    recordDenied('GET /api/v1/profiles/{id}/picture');
    recordSuccess('PUT /api/v1/profiles/me/picture');
    isolated.add('PUT /api/v1/profiles/me/picture');
  } finally {
    const removed = await call('DELETE', picture, freshToken);
    assert.equal(removed.status, 200);
    assertNoStore(removed, picture);
    assert.equal((await removed.json()).id, ownProfile.id);
  }
  assert.equal((await call('GET', mine, freshToken)).status, 404);
  await assertOtherPictureUnchanged();
  recordSuccess('DELETE /api/v1/profiles/me/picture');
  isolated.add('DELETE /api/v1/profiles/me/picture');
  assert.deepEqual(await privateRead('/profiles/me', tokens.outsider), otherProfile);
  assert.deepEqual(await privateRead('/profiles/me/details', tokens.outsider), otherDetails);
  assert.notDeepEqual(otherDetails, details);
  isolated.add('PUT /api/v1/profiles/me');
  isolated.add('PUT /api/v1/profiles/me/details');
  isolated.add('GET /api/v1/profiles/me/details');

  // POST /identity-checks/me + invalid scenario 400 + real-ID outsider denial + reviewer approval
  const badId = await call('POST', '/identity-checks/me', freshToken, {
    scenario: 'invalid_scenario',
  });
  assert.equal(badId.status, 400, 'Invalid identity scenario must return 400');
  recordInvalid('POST /api/v1/identity-checks/me');

  const idSub = await call('POST', '/identity-checks/me', freshToken, {
    scenario: 'sample_match',
  });
  assert.equal(idSub.status, 201, 'POST /identity-checks/me');
  assertNoStore(idSub, 'POST /identity-checks/me');
  const idCase = await idSub.json();
  assert.ok(idCase.id);
  assert.equal((await privateRead('/identity-checks/me', freshToken)).request?.id, idCase.id);
  assert.deepEqual(await privateRead('/identity-checks/me', tokens.outsider), otherIdentity);
  assert.notEqual(otherIdentity.request?.id, idCase.id);
  isolated.add('GET /api/v1/identity-checks/me');
  isolated.add('POST /api/v1/identity-checks/me');
  recordSuccess('POST /api/v1/identity-checks/me');

  assertDenied(
    await call('PUT', `/identity-checks/reviews/${idCase.id}`, tokens.outsider, {
      decision: 'demo_approved',
    }),
    'outsider PUT /identity-checks/reviews/:realId',
  );
  recordDenied('PUT /api/v1/identity-checks/reviews/{id}');

  const idDecide = await call('PUT', `/identity-checks/reviews/${idCase.id}`, tokens.reviewer, {
    decision: 'demo_approved',
  });
  assert.equal(idDecide.status, 200, 'reviewer PUT /identity-checks/reviews/:id');
  assertNoStore(idDecide, 'PUT /identity-checks/reviews/:id');
  recordSuccess('PUT /api/v1/identity-checks/reviews/{id}');
});

// 14. Disposable Listing Media Pipeline, Ownership Simulation, Listing Reports & Independent Appeal
let disposableListingId;
let disposableListingRemovedFromPublic = false;
try {
await check('Disposable Listing: media upload/finalize/public WebP/caption/order/delete, publish, ownership, report & appeal', async () => {
  const createRes = await call('POST', '/properties', tokens.owner, {
    title: 'Disposable Matrix Full-Lifecycle Listing',
    city: 'Amman',
    addressLine: 'Private Disposable Lane 101',
    description: 'Isolated verification fixture',
    listingPurpose: 'rent',
    monthlyRentJod: '375.500',
    salePriceJod: null,
  });
  assert.equal(createRes.status, 201);
  disposableListingId = (await createRes.json()).id;

  // PUT /properties/mine/:id/discovery
  const discRes = await call('PUT', `/properties/mine/${disposableListingId}/discovery`, tokens.owner, {
    neighborhood: 'Khalda',
    amenities: ['parking', 'elevator'],
    latitudeE2: 3198,
    longitudeE2: 3586,
  });
  assert.equal(discRes.status, 204, 'owner PUT /properties/mine/:id/discovery');
  recordSuccess('PUT /api/v1/properties/mine/{id}/discovery');

  // Reserve, read receipt, upload PNG, finalize, read owner WebP, caption, order
  const resUpload = await call(
    'POST',
    `/properties/mine/${disposableListingId}/photo-uploads`,
    tokens.owner,
    { contentType: 'image/png' },
    { 'Idempotency-Key': randomUUID() },
  );
  assert.equal(resUpload.status, 201, 'POST photo-uploads');
  assertNoStore(resUpload, 'POST photo-uploads');
  const uploadReceipt = await resUpload.json();
  recordSuccess('POST /api/v1/properties/mine/{propertyId}/photo-uploads');

  const getReceipt = await call(
    'GET',
    `/properties/mine/${disposableListingId}/photo-uploads/${uploadReceipt.id}`,
    tokens.owner,
  );
  assert.equal(getReceipt.status, 200, 'GET photo-uploads/:uploadId');
  assertNoStore(getReceipt, 'GET photo-uploads/:uploadId');
  recordSuccess('GET /api/v1/properties/mine/{propertyId}/photo-uploads/{uploadId}');
  assertDenied(
    await call(
      'GET',
      `/properties/mine/${disposableListingId}/photo-uploads/${uploadReceipt.id}`,
      tokens.outsider,
    ),
    'outsider GET photo-uploads/:uploadId',
  );
  recordDenied('GET /api/v1/properties/mine/{propertyId}/photo-uploads/{uploadId}');

  await uploadToQuarantine(uploadReceipt.bucket, uploadReceipt.objectPath, tokens.owner);

  assertDenied(
    await call('PUT', `/properties/mine/${disposableListingId}/photos/${uploadReceipt.id}/finalize`, tokens.outsider),
    'outsider PUT listing photo finalize',
  );
  recordDenied('PUT /api/v1/properties/mine/{propertyId}/photos/{uploadId}/finalize');

  const finRes = await call(
    'PUT',
    `/properties/mine/${disposableListingId}/photos/${uploadReceipt.id}/finalize`,
    tokens.owner,
  );
  assert.equal(finRes.status, 200, 'PUT listing photo finalize');
  assertNoStore(finRes, 'PUT listing photo finalize');
  const photo = await finRes.json();
  recordSuccess('PUT /api/v1/properties/mine/{propertyId}/photos/{uploadId}/finalize');

  const ownerImg = await call(
    'GET',
    `/properties/mine/${disposableListingId}/photos/${photo.id}/content`,
    tokens.owner,
  );
  assert.equal(ownerImg.status, 200, 'owner GET photo content');
  assertNoStore(ownerImg, 'owner GET photo content');
  assert.ok((ownerImg.headers.get('content-type') ?? '').includes('image/webp'));
  recordSuccess('GET /api/v1/properties/mine/{propertyId}/photos/{photoId}/content');
  assertDenied(
    await call('GET', `/properties/mine/${disposableListingId}/photos/${photo.id}/content`, tokens.outsider),
    'outsider GET owner photo content',
  );
  recordDenied('GET /api/v1/properties/mine/{propertyId}/photos/{photoId}/content');

  assertDenied(
    await call('PUT', `/properties/mine/${disposableListingId}/photos/${photo.id}/caption`, tokens.outsider, {
      caption: 'Outsider tamper caption',
    }),
    'outsider PUT photo caption on real photoId',
  );
  recordDenied('PUT /api/v1/properties/mine/{propertyId}/photos/{photoId}/caption');
  assert.equal(
    (await call('PUT', `/properties/mine/${disposableListingId}/photos/${photo.id}/caption`, tokens.owner, {
      caption: 'Disposable living room',
    })).status,
    204,
  );
  recordSuccess('PUT /api/v1/properties/mine/{propertyId}/photos/{photoId}/caption');

  assertDenied(
    await call('PUT', `/properties/mine/${disposableListingId}/photos/order`, tokens.outsider, { ids: [photo.id] }),
    'outsider PUT photo order',
  );
  recordDenied('PUT /api/v1/properties/mine/{propertyId}/photos/order');
  assert.equal(
    (await call('PUT', `/properties/mine/${disposableListingId}/photos/order`, tokens.owner, { ids: [photo.id] })).status,
    204,
  );
  recordSuccess('PUT /api/v1/properties/mine/{propertyId}/photos/order');

  // Publish draft -> verify public processed WebP content (public route, role denial N/A)
  assert.equal(
    (await call('POST', `/properties/drafts/${disposableListingId}/publish`, tokens.owner)).status,
    204,
  );
  recordSuccess('POST /api/v1/properties/drafts/{id}/publish');

  const mine = `/properties/mine/${disposableListingId}`;
  for (const action of ['unpublish', 'unarchive']) {
    if (action === 'unarchive') {
      assert.equal((await call('POST', `${mine}/archive`, tokens.owner)).status, 204);
    }
    const operation = `POST /api/v1/properties/mine/{id}/${action}`;
    const endpoint = `${mine}/${action}`;
    assert.equal((await call('POST', endpoint, tokens.outsider)).status, 404);
    const before = await call('GET', mine, tokens.owner);
    assert.equal((await before.json()).status, action === 'unpublish' ? 'available' : 'archived');
    recordDenied(operation);
    for (let attempt = 0; attempt < 2; attempt++) {
      assert.equal((await call('POST', endpoint, tokens.owner)).status, 204);
    }
    assert.equal((await (await call('GET', mine, tokens.owner)).json()).status, 'draft');
    assert.equal((await call('GET', `/properties/${disposableListingId}`, null)).status, 404);
    recordSuccess(operation);
    assert.equal((await call('POST', `/properties/drafts/${disposableListingId}/publish`, tokens.owner)).status, 204);
  }

  await check('Favorites and collections stay private on a shared listing',
    () => checkFavorites(disposableListingId));

  const pubImg = await call('GET', `/properties/${disposableListingId}/photos/${photo.id}/content`, null);
  assert.equal(pubImg.status, 200, 'public GET photo content');
  assertNoStore(pubImg, 'public GET photo content');
  assert.ok((pubImg.headers.get('content-type') ?? '').includes('image/webp'));
  recordSuccess('GET /api/v1/properties/{propertyId}/photos/{photoId}/content');

  // Real-ID outsider delete denial before owner deletes photo
  assertDenied(
    await call('DELETE', `/properties/mine/${disposableListingId}/photos/${photo.id}`, tokens.outsider),
    'outsider DELETE photo on real photoId',
  );
  recordDenied('DELETE /api/v1/properties/mine/{propertyId}/photos/{photoId}');
  assert.equal(
    (await call('DELETE', `/properties/mine/${disposableListingId}/photos/${photo.id}`, tokens.owner)).status,
    204,
  );
  recordSuccess('DELETE /api/v1/properties/mine/{propertyId}/photos/{photoId}');
  // Verify deleted photo is no longer served publicly
  assert.equal(
    (await call('GET', `/properties/${disposableListingId}/photos/${photo.id}/content`, null)).status,
    404,
    'Deleted listing photo must return 404 publicly',
  );

  // Simulated ownership submission & reviewer decision (with real-ID outsider denial)
  assertDenied(
    await call('POST', `/ownership-checks/listings/${disposableListingId}`, tokens.outsider, { scenario: 'sample_match' }),
    'outsider POST ownership-checks',
  );
  recordDenied('POST /api/v1/ownership-checks/listings/{id}');
  const ownSub = await call('POST', `/ownership-checks/listings/${disposableListingId}`, tokens.owner, {
    scenario: 'sample_match',
  });
  assert.equal(ownSub.status, 201, 'owner POST ownership-checks');
  assertNoStore(ownSub, 'POST ownership-checks');
  const ownCase = await ownSub.json();
  recordSuccess('POST /api/v1/ownership-checks/listings/{id}');
  assertDenied(
    await call('PUT', `/ownership-checks/reviews/${ownCase.id}`, tokens.outsider, {
      decision: 'demo_approved',
    }),
    'outsider PUT ownership-checks review on real case id',
  );
  recordDenied('PUT /api/v1/ownership-checks/reviews/{id}');
  const ownDec = await call('PUT', `/ownership-checks/reviews/${ownCase.id}`, tokens.reviewer, {
    decision: 'demo_approved',
  });
  assert.equal(ownDec.status, 200, 'reviewer PUT ownership-checks decision');
  recordSuccess('PUT /api/v1/ownership-checks/reviews/{id}');

  // Listing report -> real-ID outsider denial -> reviewer dismiss -> reporter appeal -> conflict/outsider denial -> independent appeal reviewer decision
  assertDenied(
    await call('POST', '/listing-reports', tokens.owner, {
      propertyId: disposableListingId,
      reason: 'other',
      details: 'owner self-report must be denied',
    }, { 'Idempotency-Key': randomUUID() }),
    'owner self POST /listing-reports',
  );
  recordDenied('POST /api/v1/listing-reports');

  const repRes = await call('POST', '/listing-reports', tokens.renter, {
    propertyId: disposableListingId,
    reason: 'misleading_information',
    details: 'Disposable report for permission matrix',
  }, { 'Idempotency-Key': randomUUID() });
  assert.equal(repRes.status, 201, 'renter POST /listing-reports');
  assertNoStore(repRes, 'POST /listing-reports');
  const report = await repRes.json();
  await isolatedList('/listing-reports', tokens.renter, report.id);
  recordSuccess('POST /api/v1/listing-reports');

  assertDenied(
    await call('POST', `/moderation/listing-reports/${report.id}/decision`, tokens.outsider, {
      decision: 'dismissed',
      rationale: 'outsider cannot decide real report',
    }),
    'outsider POST moderation decision on real report.id',
  );
  recordDenied('POST /api/v1/moderation/listing-reports/{id}/decision');

  assert.equal(
    (await call('POST', `/moderation/listing-reports/${report.id}/decision`, tokens.reviewer, {
      decision: 'dismissed',
      rationale: 'Disposable check dismissal',
    })).status,
    204,
  );
  recordSuccess('POST /api/v1/moderation/listing-reports/{id}/decision');

  assertDenied(
    await call('PUT', `/listing-reports/${report.id}/appeal`, tokens.outsider, { grounds: 'unauthorized appeal' }),
    'outsider PUT listing-report appeal',
  );
  recordDenied('PUT /api/v1/listing-reports/{reportId}/appeal');

  const appSub = await call('PUT', `/listing-reports/${report.id}/appeal`, tokens.renter, {
    grounds: 'Disposable appeal grounds for matrix verification',
  });
  assert.equal(appSub.status, 200, 'renter PUT appeal');
  assertNoStore(appSub, 'PUT appeal');
  recordSuccess('PUT /api/v1/listing-reports/{reportId}/appeal');

  const appRead = await call('GET', `/listing-reports/${report.id}/appeal`, tokens.renter);
  assert.equal(appRead.status, 200, 'renter GET appeal');
  assertNoStore(appRead, 'GET appeal');
  recordSuccess('GET /api/v1/listing-reports/{reportId}/appeal');
  assertDenied(
    await call('GET', `/listing-reports/${report.id}/appeal`, tokens.outsider),
    'outsider GET appeal',
  );
  recordDenied('GET /api/v1/listing-reports/{reportId}/appeal');

  // Original reviewer (conflict of interest) AND outsider must both be denied on real appeal decision
  assertDenied(
    await call('POST', `/moderation/listing-report-appeals/${report.id}/decision`, tokens.reviewer, {
      decision: 'dismissal_confirmed',
      rationale: 'original reviewer conflict check',
    }),
    'original reviewer conflict POST appeal decision on real report.id',
  );
  assertDenied(
    await call('POST', `/moderation/listing-report-appeals/${report.id}/decision`, tokens.outsider, {
      decision: 'dismissal_confirmed',
      rationale: 'outsider cannot decide real appeal',
    }),
    'outsider POST appeal decision on real report.id',
  );
  recordDenied('POST /api/v1/moderation/listing-report-appeals/{reportId}/decision');

  assert.equal(
    (await call('POST', `/moderation/listing-report-appeals/${report.id}/decision`, tokens.appeal, {
      decision: 'dismissal_confirmed',
      rationale: 'Independent appeal reviewer decision',
    })).status,
    204,
  );
  recordSuccess('POST /api/v1/moderation/listing-report-appeals/{reportId}/decision');
});

// 15. Disposable Conversation, Message, Conversation Report, Viewing, Offer & Notification Ack
let dispContractId;
await check('Disposable Conversation, Viewing, Offer, Agreement Signing, PDF/QR Verifier, Activation, Renewal & Tenancy Operations', async () => {
  // Owner cannot open conversation with self
  assertDenied(
    await call('POST', '/conversations', tokens.owner, { propertyId: disposableListingId }),
    'owner self POST /conversations',
  );
  recordDenied('POST /api/v1/conversations');

  const convRes = await call('POST', '/conversations', tokens.renter, {
    propertyId: disposableListingId,
  });
  assert.equal(convRes.status, 201, 'renter POST /conversations');
  const conv = await convRes.json();
  recordSuccess('POST /api/v1/conversations');

  const msgRes = await call(
    'POST',
    `/conversations/${conv.id}/messages`,
    tokens.renter,
    { body: 'Disposable verification message' },
    { 'Idempotency-Key': randomUUID() },
  );
  assert.equal(msgRes.status, 201, 'renter POST message');
  const msg = await msgRes.json();
  recordSuccess('POST /api/v1/conversations/{id}/messages');

  // Conversation report + outsider denial + reviewer decision
  assertDenied(
    await call('POST', '/conversation-reports', tokens.outsider, {
      conversationId: conv.id,
      kind: 'message',
      messageId: msg.id,
      reason: 'other',
      details: 'outsider cannot report private conversation',
    }, { 'Idempotency-Key': randomUUID() }),
    'outsider POST /conversation-reports',
  );
  recordDenied('POST /api/v1/conversation-reports');

  const cRep = await call('POST', '/conversation-reports', tokens.owner, {
    conversationId: conv.id,
    kind: 'message',
    messageId: msg.id,
    reason: 'other',
    details: 'Disposable conversation report',
  }, { 'Idempotency-Key': randomUUID() });
  assert.equal(cRep.status, 201, 'owner POST /conversation-reports');
  const cRepBody = await cRep.json();
  await isolatedList('/conversation-reports', tokens.owner, cRepBody.id);
  recordSuccess('POST /api/v1/conversation-reports');

  assertDenied(
    await call('PUT', `/conversation-reports/queue/${cRepBody.id}`, tokens.outsider, {
      decision: 'dismissed',
      rationale: 'outsider cannot decide real conversation report',
    }),
    'outsider PUT /conversation-reports/queue/:realId',
  );
  recordDenied('PUT /api/v1/conversation-reports/queue/{id}');

  assert.equal(
    (await call('PUT', `/conversation-reports/queue/${cRepBody.id}`, tokens.reviewer, {
      decision: 'dismissed',
      rationale: 'Disposable dismissal',
    })).status,
    204,
  );
  recordSuccess('PUT /api/v1/conversation-reports/queue/{id}');

  // Viewing request, read, outsider denial & confirm (unique future timestamp for repeatability across runs)
  const uniqueViewingAt = new Date(
    Date.now() + (45 + Math.floor(Math.random() * 300)) * 86400000 + Math.floor(Math.random() * 3600000),
  ).toISOString();
  const vReq = await call('POST', '/viewings', tokens.renter, {
    conversationId: conv.id,
    startsAt: uniqueViewingAt,
    durationMinutes: 30,
  }, { 'Idempotency-Key': randomUUID() });
  assert.equal(vReq.status, 201, 'renter POST /viewings');
  const viewing = await vReq.json();
  recordSuccess('POST /api/v1/viewings');

  const vRead = await call('GET', `/viewings/${viewing.id}`, tokens.renter);
  assert.equal(vRead.status, 200, 'renter GET /viewings/:id');
  assertNoStore(vRead, 'GET /viewings/:id');
  recordSuccess('GET /api/v1/viewings/{id}');
  assertDenied(
    await call('GET', `/viewings/${viewing.id}`, tokens.outsider),
    'outsider GET /viewings/:realId',
  );
  recordDenied('GET /api/v1/viewings/{id}');

  assert.equal(
    (await call('POST', `/viewings/${viewing.id}/confirm`, tokens.owner)).status,
    200,
  );
  recordSuccess('POST /api/v1/viewings/{id}/{action}');

  // Offer create -> counter -> accept (listing becomes reserved!)
  const todayIso = new Date().toISOString().slice(0, 10);
  const sixMonthsLater = new Date(Date.now() + 180 * 86400000).toISOString().slice(0, 10);
  const nextYearEnd = new Date(Date.now() + 365 * 86400000).toISOString().slice(0, 10);

  assertDenied(
    await call('POST', '/offers', tokens.owner, {
      propertyId: disposableListingId,
      monthlyRentJod: '375.500',
      startsOn: todayIso,
      endsOn: sixMonthsLater,
    }, { 'Idempotency-Key': randomUUID() }),
    'owner self POST /offers',
  );
  recordDenied('POST /api/v1/offers');

  const offRes = await call('POST', '/offers', tokens.renter, {
    propertyId: disposableListingId,
    monthlyRentJod: '370.000',
    startsOn: todayIso,
    endsOn: sixMonthsLater,
  }, { 'Idempotency-Key': randomUUID() });
  assert.equal(offRes.status, 201, 'renter POST /offers');
  const offBody = await offRes.json();
  const dispOfferId = offBody.offer?.id ?? offBody.id;
  recordSuccess('POST /api/v1/offers');

  const cntRes = await call('POST', `/offers/${dispOfferId}/counter`, tokens.owner, {
    expectedRevision: 1,
    monthlyRentJod: '375.500',
    startsOn: todayIso,
    endsOn: sixMonthsLater,
  }, { 'Idempotency-Key': randomUUID() });
  assert.equal(cntRes.status, 200, 'owner POST /offers/:id/counter');
  recordSuccess('POST /api/v1/offers/{id}/counter');

  const accRes = await call('POST', `/offers/${dispOfferId}/accept`, tokens.renter, {
    expectedRevision: 2,
  }, { 'Idempotency-Key': randomUUID() });
  assert.equal(accRes.status, 200, 'renter POST /offers/:id/accept');
  disposableListingRemovedFromPublic = true;
  recordSuccess('POST /api/v1/offers/{id}/{action}');

  const dealPath = '/properties/deals/' + disposableListingId;
  for (const token of [tokens.owner, tokens.renter]) {
    const home = await privateRead(dealPath, token);
    assert.equal(home.id, disposableListingId);
    assert.ok(home.title && home.city);
    const allowed = new Set(['id', 'title', 'city', 'neighborhood', 'bedrooms', 'bathrooms', 'areaSqm', 'monthlyRent', 'cover']);
    assert.ok(Object.keys(home).every((key) => allowed.has(key)), 'Unexpected private deal field');
  }
  assertDenied(await call('GET', dealPath, tokens.outsider), 'Unrelated deal lookup');
  recordSuccess('GET /api/v1/properties/deals/{id}');
  recordDenied('GET /api/v1/properties/deals/{id}');

  // Notification read acknowledgement + outsider denial (asserts real notification exists)
  const ownerNotifs = await (await call('GET', '/notifications?limit=10', tokens.owner)).json();
  const sampleNotif = ownerNotifs.items?.[0];
  assert.ok(sampleNotif?.id, 'Expected at least one owner notification after disposable message/offer');
  assertDenied(
    await call('POST', `/notifications/${sampleNotif.id}/read`, tokens.outsider),
    'outsider POST /notifications/:id/read',
  );
  recordDenied('POST /api/v1/notifications/{id}/read');
  const ackRes = await call('POST', `/notifications/${sampleNotif.id}/read`, tokens.owner);
  assert.equal(ackRes.status, 200, 'owner POST /notifications/:id/read');
  recordSuccess('POST /api/v1/notifications/{id}/read');

  assertDenied(
    await call('POST', '/notifications/read-all', tokens.outsider, { throughId: sampleNotif.id }),
    'outsider POST /notifications/read-all with owner notification id',
  );
  recordDenied('POST /api/v1/notifications/read-all');
  const readAllRes = await call('POST', '/notifications/read-all', tokens.owner, { throughId: sampleNotif.id });
  assert.equal(readAllRes.status, 204, 'owner POST /notifications/read-all');
  recordSuccess('POST /api/v1/notifications/read-all');

  // Contract draft from offer + revision + reviews + simulated signing + PDF + HTML verifier + activation
  assertDenied(
    await call('POST', '/contracts/from-offer', tokens.outsider, { offerId: dispOfferId }),
    'outsider POST /contracts/from-offer',
  );
  recordDenied('POST /api/v1/contracts/from-offer');

  const cDraftRes = await call('POST', '/contracts/from-offer', tokens.owner, {
    offerId: dispOfferId,
  });
  assert.equal(cDraftRes.status, 201, 'owner POST /contracts/from-offer');
  const cDraft = await cDraftRes.json();
  dispContractId = cDraft.id;
  const v1Id = cDraft.currentVersion?.id ?? cDraft.versions?.at(-1)?.id;
  recordSuccess('POST /api/v1/contracts/from-offer');

  const v2Res = await call('POST', `/contracts/${dispContractId}/versions`, tokens.owner, {
    expectedVersionId: v1Id,
    monthlyRentJod: '375.250',
    startsOn: todayIso,
    endsOn: sixMonthsLater,
  }, { 'Idempotency-Key': randomUUID() });
  assert.equal(v2Res.status, 201, 'owner POST /contracts/:id/versions');
  const v2 = await v2Res.json();
  const dispVersionId = v2.id;
  recordSuccess('POST /api/v1/contracts/{id}/versions');

  assert.equal(
    (await call('POST', `/contracts/${dispContractId}/versions/${dispVersionId}/reviews`, tokens.owner, {
      decision: 'approved',
    })).status,
    201,
  );
  assert.equal(
    (await call('POST', `/contracts/${dispContractId}/versions/${dispVersionId}/reviews`, tokens.renter, {
      decision: 'approved',
    })).status,
    201,
  );
  recordSuccess('POST /api/v1/contracts/{id}/versions/{versionId}/reviews');

  const reviewsState = await (
    await call('GET', `/contracts/${dispContractId}/versions/${dispVersionId}/reviews`, tokens.owner)
  ).json();
  const frozenSha = reviewsState.frozenReviewCopy?.sha256;
  assert.ok(frozenSha, `Missing frozenReviewCopy.sha256 in reviews: ${JSON.stringify(reviewsState)}`);

  for (const [role, tok] of [
    ['owner', tokens.owner],
    ['renter', tokens.renter],
  ]) {
    const beforeSigningMailIds = await snapshotMailpitIds();
    const chRes = await call(
      'POST',
      `/contracts/${dispContractId}/versions/${dispVersionId}/signing/challenges`,
      tok,
      { expectedSha256: frozenSha },
    );
    assert.equal(chRes.status, 201, `${role} POST signing/challenges`);
    const ch = await chRes.json();
    recordSuccess('POST /api/v1/contracts/{id}/versions/{versionId}/signing/challenges');

    const mailDetail = await fetchLatestMailpitDetail(
      users[role].email,
      'signing',
      beforeSigningMailIds,
    );
    const signingCode = extractOtp(mailDetail);
    assert.ok(signingCode, `Signing code not found in new Mailpit email for ${role}`);

    if (role === 'owner') {
      assertDenied(
        await call('POST', `/contracts/${dispContractId}/versions/${dispVersionId}/signing/confirm`, tokens.outsider, {
          expectedSha256: frozenSha,
          challengeId: ch.challengeId ?? ch.id,
          code: signingCode,
          consent: true,
        }),
        'outsider POST signing/confirm',
      );
      recordDenied('POST /api/v1/contracts/{id}/versions/{versionId}/signing/confirm');
    }

    const cfRes = await call(
      'POST',
      `/contracts/${dispContractId}/versions/${dispVersionId}/signing/confirm`,
      tok,
      {
        expectedSha256: frozenSha,
        challengeId: ch.challengeId ?? ch.id,
        code: signingCode,
        consent: true,
      },
    );
    assert.equal(cfRes.status, 200, `${role} POST signing/confirm`);
    recordSuccess('POST /api/v1/contracts/{id}/versions/{versionId}/signing/confirm');
  }

  // Issue protected PDF + public HTML verification page (public route, role denial N/A)
  assertDenied(
    await call('POST', `/contracts/${dispContractId}/versions/${dispVersionId}/document`, tokens.outsider, {
      expectedSha256: frozenSha,
    }),
    'outsider POST document',
  );
  recordDenied('POST /api/v1/contracts/{id}/versions/{versionId}/document');

  const docRes = await call(
    'POST',
    `/contracts/${dispContractId}/versions/${dispVersionId}/document`,
    tokens.owner,
    { expectedSha256: frozenSha },
  );
  assert.equal(docRes.status, 201, 'owner POST document');
  const docBody = await docRes.json();
  recordSuccess('POST /api/v1/contracts/{id}/versions/{versionId}/document');

  const verifyHtml = await call('GET', `/agreement-verification/${docBody.id}`, null);
  assert.equal(verifyHtml.status, 200, 'public GET agreement-verification/:id');
  assertNoStore(verifyHtml, 'GET agreement-verification/:id');
  assert.ok((verifyHtml.headers.get('content-type') ?? '').includes('text/html'));
  recordSuccess('GET /api/v1/agreement-verification/{id}');

  // Activate tenancy on eligible today start date
  assertDenied(
    await call('POST', `/contracts/${dispContractId}/versions/${dispVersionId}/signing/activate`, tokens.outsider, {
      expectedSha256: frozenSha,
    }),
    'outsider POST signing/activate',
  );
  recordDenied('POST /api/v1/contracts/{id}/versions/{versionId}/signing/activate');

  assert.equal(
    (await call('POST', `/contracts/${dispContractId}/versions/${dispVersionId}/signing/activate`, tokens.owner, {
      expectedSha256: frozenSha,
    })).status,
    204,
  );
  recordSuccess('POST /api/v1/contracts/{id}/versions/{versionId}/signing/activate');

  // Inspections + Review + Private Inspection Photo Upload/Finalize/Download
  assertDenied(
    await call('POST', '/inspections', tokens.outsider, {
      contractId: dispContractId,
      type: 'check_in',
      summaryNotes: 'unauthorized',
      findings: [{ room: 'Living', item: 'Walls', condition: 'good', note: 'ok' }],
    }, { 'Idempotency-Key': randomUUID() }),
    'outsider POST /inspections',
  );
  recordDenied('POST /api/v1/inspections');

  const inspRes = await call('POST', '/inspections', tokens.renter, {
    contractId: dispContractId,
    type: 'check_in',
    summaryNotes: 'Disposable check-in inspection',
    findings: [{ room: 'Living', item: 'Walls', condition: 'good', note: 'Clean walls' }],
  }, { 'Idempotency-Key': randomUUID() });
  assert.equal(inspRes.status, 201, 'renter POST /inspections');
  const insp = await inspRes.json();
  recordSuccess('POST /api/v1/inspections');

  for (const [p, op] of [
    [`/inspections/${insp.id}`, 'GET /api/v1/inspections/{id}'],
    [`/inspections/${insp.id}/review`, 'GET /api/v1/inspections/{id}/review'],
    [`/inspections/${insp.id}/photos`, 'GET /api/v1/inspections/{id}/photos'],
  ]) {
    const ok = await call('GET', p, tokens.renter);
    assert.equal(ok.status, 200, `renter ${p}`);
    assertNoStore(ok, p);
    recordSuccess(op);
    assertDenied(await call('GET', p, tokens.outsider), `outsider ${p}`);
    recordDenied(op);
  }

  assertDenied(
    await call('PUT', `/inspections/${insp.id}/review`, tokens.outsider, { decision: 'acknowledged' }),
    'outsider PUT /inspections/:id/review',
  );
  recordDenied('PUT /api/v1/inspections/{id}/review');
  assert.equal(
    (await call('PUT', `/inspections/${insp.id}/review`, tokens.owner, { decision: 'acknowledged' })).status,
    200,
  );
  recordSuccess('PUT /api/v1/inspections/{id}/review');

  assertDenied(
    await call('POST', `/inspections/${insp.id}/evidence-uploads`, tokens.outsider, { contentType: 'image/png' }, { 'Idempotency-Key': randomUUID() }),
    'outsider POST evidence-uploads',
  );
  recordDenied('POST /api/v1/inspections/{id}/evidence-uploads');

  const evUpRes = await call(
    'POST',
    `/inspections/${insp.id}/evidence-uploads`,
    tokens.renter,
    { contentType: 'image/png' },
    { 'Idempotency-Key': randomUUID() },
  );
  assert.equal(evUpRes.status, 201, 'renter POST evidence-uploads');
  const evUp = await evUpRes.json();
  recordSuccess('POST /api/v1/inspections/{id}/evidence-uploads');

  assertDenied(
    await call('GET', `/inspections/${insp.id}/evidence-uploads/${evUp.id}`, tokens.outsider),
    'outsider GET evidence-uploads/:uploadId',
  );
  recordDenied('GET /api/v1/inspections/{id}/evidence-uploads/{uploadId}');
  const evGet = await call('GET', `/inspections/${insp.id}/evidence-uploads/${evUp.id}`, tokens.renter);
  assert.equal(evGet.status, 200);
  assertNoStore(evGet, 'GET evidence-uploads/:uploadId');
  recordSuccess('GET /api/v1/inspections/{id}/evidence-uploads/{uploadId}');

  await uploadToQuarantine(evUp.bucket, evUp.objectPath, tokens.renter);

  assertDenied(
    await call('PUT', `/inspections/${insp.id}/photos/${evUp.id}/finalize`, tokens.outsider),
    'outsider PUT inspection photo finalize',
  );
  recordDenied('PUT /api/v1/inspections/{id}/photos/{photoId}/finalize');
  const evFin = await call('PUT', `/inspections/${insp.id}/photos/${evUp.id}/finalize`, tokens.renter);
  assert.equal(evFin.status, 200, 'renter PUT inspection photo finalize');
  recordSuccess('PUT /api/v1/inspections/{id}/photos/{photoId}/finalize');

  assertDenied(
    await call('GET', `/inspections/${insp.id}/photos/${evUp.id}/content`, tokens.outsider),
    'outsider GET inspection photo content',
  );
  recordDenied('GET /api/v1/inspections/{id}/photos/{photoId}/content');
  const evImg = await call('GET', `/inspections/${insp.id}/photos/${evUp.id}/content`, tokens.owner);
  assert.equal(evImg.status, 200, 'owner GET inspection photo content');
  assertNoStore(evImg, 'GET inspection photo content');
  assert.ok((evImg.headers.get('content-type') ?? '').includes('image/webp'));
  recordSuccess('GET /api/v1/inspections/{id}/photos/{photoId}/content');

  // Maintenance + Assignment + Private Photo Upload/Read + Status Advance
  assertDenied(
    await call('POST', '/maintenance', tokens.outsider, {
      contractId: dispContractId,
      title: 'Unauthorized leak',
      description: 'Blocked',
      priority: 'routine',
    }, { 'Idempotency-Key': randomUUID() }),
    'outsider POST /maintenance',
  );
  recordDenied('POST /api/v1/maintenance');

  const mRes = await call('POST', '/maintenance', tokens.renter, {
    contractId: dispContractId,
    title: 'Disposable kitchen tap',
    description: 'Verification maintenance item',
    priority: 'routine',
  }, { 'Idempotency-Key': randomUUID() });
  assert.equal(mRes.status, 201, 'renter POST /maintenance');
  const maint = await mRes.json();
  recordSuccess('POST /api/v1/maintenance');

  for (const [p, op] of [
    [`/maintenance/${maint.id}`, 'GET /api/v1/maintenance/{id}'],
    [`/maintenance/${maint.id}/assignment`, 'GET /api/v1/maintenance/{id}/assignment'],
    [`/maintenance/${maint.id}/photos`, 'GET /api/v1/maintenance/{id}/photos'],
  ]) {
    const ok = await call('GET', p, tokens.renter);
    assert.equal(ok.status, 200, `renter ${p}`);
    assertNoStore(ok, p);
    recordSuccess(op);
    assertDenied(await call('GET', p, tokens.outsider), `outsider ${p}`);
    recordDenied(op);
  }

  assertDenied(
    await call('PUT', `/maintenance/${maint.id}/assignment`, tokens.outsider, { coordinator: 'lessor' }, { 'Idempotency-Key': randomUUID() }),
    'outsider PUT maintenance assignment',
  );
  recordDenied('PUT /api/v1/maintenance/{id}/assignment');
  assert.equal(
    (await call('PUT', `/maintenance/${maint.id}/assignment`, tokens.owner, { coordinator: 'lessor' }, { 'Idempotency-Key': randomUUID() })).status,
    200,
  );
  recordSuccess('PUT /api/v1/maintenance/{id}/assignment');

  assertDenied(
    await call('POST', `/maintenance/${maint.id}/photos`, tokens.outsider, {
      contentType: 'image/png',
      image: tinyPngBase64,
    }, { 'Idempotency-Key': randomUUID() }),
    'outsider POST maintenance photo',
  );
  recordDenied('POST /api/v1/maintenance/{id}/photos');

  const mpRes = await call('POST', `/maintenance/${maint.id}/photos`, tokens.renter, {
    contentType: 'image/png',
    image: tinyPngBase64,
  }, { 'Idempotency-Key': randomUUID() });
  assert.equal(mpRes.status, 201, 'renter POST maintenance photo');
  const mPhoto = await mpRes.json();
  recordSuccess('POST /api/v1/maintenance/{id}/photos');

  assertDenied(
    await call('GET', `/maintenance/${maint.id}/photos/${mPhoto.id}/content`, tokens.outsider),
    'outsider GET maintenance photo content',
  );
  recordDenied('GET /api/v1/maintenance/{id}/photos/{photoId}/content');
  const mpImg = await call('GET', `/maintenance/${maint.id}/photos/${mPhoto.id}/content`, tokens.owner);
  assert.equal(mpImg.status, 200, 'owner GET maintenance photo content');
  assertNoStore(mpImg, 'GET maintenance photo content');
  assert.ok((mpImg.headers.get('content-type') ?? '').includes('image/webp'));
  recordSuccess('GET /api/v1/maintenance/{id}/photos/{photoId}/content');

  assertDenied(
    await call('POST', `/maintenance/${maint.id}/status`, tokens.outsider, { status: 'acknowledged' }, { 'Idempotency-Key': randomUUID() }),
    'outsider POST maintenance status',
  );
  recordDenied('POST /api/v1/maintenance/{id}/status');
  assert.equal(
    (await call('POST', `/maintenance/${maint.id}/status`, tokens.owner, { status: 'acknowledged' }, { 'Idempotency-Key': randomUUID() })).status,
    200,
  );
  recordSuccess('POST /api/v1/maintenance/{id}/status');

  // Simulated Rent Ledger (create, simulate-payment, simulate-cliq, reconcile) & Deposit Ledger
  assertDenied(
    await call('POST', '/rent-ledger', tokens.outsider, { contractId: dispContractId, dueOn: todayIso }, { 'Idempotency-Key': randomUUID() }),
    'outsider POST /rent-ledger',
  );
  recordDenied('POST /api/v1/rent-ledger');

  const rc1Res = await call('POST', '/rent-ledger', tokens.owner, {
    contractId: dispContractId,
    dueOn: todayIso,
  }, { 'Idempotency-Key': randomUUID() });
  assert.equal(rc1Res.status, 201, 'owner POST /rent-ledger #1');
  const rc1 = await rc1Res.json();
  recordSuccess('POST /api/v1/rent-ledger');

  const rc1Get = await call('GET', `/rent-ledger/${rc1.id}`, tokens.renter);
  assert.equal(rc1Get.status, 200, 'renter GET /rent-ledger/:id');
  assertNoStore(rc1Get, 'GET /rent-ledger/:id');
  recordSuccess('GET /api/v1/rent-ledger/{id}');
  assertDenied(await call('GET', `/rent-ledger/${rc1.id}`, tokens.outsider), 'outsider GET /rent-ledger/:id');
  recordDenied('GET /api/v1/rent-ledger/{id}');

  assertDenied(
    await call('POST', `/rent-ledger/${rc1.id}/simulate-payment`, tokens.outsider, undefined, { 'Idempotency-Key': randomUUID() }),
    'outsider POST simulate-payment',
  );
  recordDenied('POST /api/v1/rent-ledger/{id}/simulate-payment');
  assert.equal(
    (await call('POST', `/rent-ledger/${rc1.id}/simulate-payment`, tokens.renter, undefined, { 'Idempotency-Key': randomUUID() })).status,
    200,
  );
  recordSuccess('POST /api/v1/rent-ledger/{id}/simulate-payment');

  const nextMonthIso = new Date(Date.now() + 31 * 86400000).toISOString().slice(0, 10);
  const rc2Res = await call('POST', '/rent-ledger', tokens.owner, {
    contractId: dispContractId,
    dueOn: nextMonthIso,
  }, { 'Idempotency-Key': randomUUID() });
  assert.equal(rc2Res.status, 201, 'owner POST /rent-ledger #2');
  const rc2 = await rc2Res.json();

  assertDenied(
    await call('POST', `/rent-ledger/${rc2.id}/simulate-cliq`, tokens.outsider, undefined, { 'Idempotency-Key': randomUUID() }),
    'outsider POST simulate-cliq',
  );
  recordDenied('POST /api/v1/rent-ledger/{id}/simulate-cliq');
  assert.equal(
    (await call('POST', `/rent-ledger/${rc2.id}/simulate-cliq`, tokens.renter, undefined, { 'Idempotency-Key': randomUUID() })).status,
    200,
  );
  recordSuccess('POST /api/v1/rent-ledger/{id}/simulate-cliq');

  assertDenied(
    await call('POST', `/rent-ledger/${rc2.id}/reconcile`, tokens.outsider, undefined, { 'Idempotency-Key': randomUUID() }),
    'outsider POST /rent-ledger/:id/reconcile',
  );
  recordDenied('POST /api/v1/rent-ledger/{id}/reconcile');
  assert.equal(
    (await call('POST', `/rent-ledger/${rc2.id}/reconcile`, tokens.owner, undefined, { 'Idempotency-Key': randomUUID() })).status,
    200,
  );
  recordSuccess('POST /api/v1/rent-ledger/{id}/reconcile');

  assert.equal(
    (await call('POST', `/deposit-ledger/${dispContractId}/events`, tokens.owner, {
      action: 'propose_hold',
      amountJod: '250.000',
    }, { 'Idempotency-Key': randomUUID() })).status,
    200,
  );
  recordSuccess('POST /api/v1/deposit-ledger/{contractId}/events');

  // Lease Renewal Proposal -> Respond -> Prepare Successor Renewal Draft
  const renewalStart = new Date(new Date(`${sixMonthsLater}T00:00:00Z`).getTime() + 86400000)
    .toISOString()
    .slice(0, 10);
  assertDenied(
    await call('POST', `/contracts/${dispContractId}/renewal`, tokens.outsider, {
      monthlyRentJod: '380.000',
      startsOn: renewalStart,
      expectedEnd: sixMonthsLater,
      endsOn: nextYearEnd,
    }, { 'Idempotency-Key': randomUUID() }),
    'outsider POST /contracts/:id/renewal',
  );
  recordDenied('POST /api/v1/contracts/{id}/renewal');

  const renPropRes = await call('POST', `/contracts/${dispContractId}/renewal`, tokens.owner, {
    monthlyRentJod: '380.000',
    startsOn: renewalStart,
    expectedEnd: sixMonthsLater,
    endsOn: nextYearEnd,
  }, { 'Idempotency-Key': randomUUID() });
  assert.equal(renPropRes.status, 201, 'owner POST /contracts/:id/renewal');
  const renProp = await renPropRes.json();
  const proposalId = renProp.proposalId ?? renProp.id;
  recordSuccess('POST /api/v1/contracts/{id}/renewal');

  assertDenied(
    await call('PUT', `/contracts/${dispContractId}/renewal/${proposalId}`, tokens.outsider, { decision: 'agreed' }),
    'outsider PUT renewal response',
  );
  recordDenied('PUT /api/v1/contracts/{id}/renewal/{proposal}');
  assert.equal(
    (await call('PUT', `/contracts/${dispContractId}/renewal/${proposalId}`, tokens.renter, { decision: 'agreed' })).status,
    204,
  );
  recordSuccess('PUT /api/v1/contracts/{id}/renewal/{proposal}');

  assertDenied(
    await call('POST', `/contracts/${dispContractId}/renewal/${proposalId}/renewal-draft`, tokens.outsider),
    'outsider POST renewal renewal-draft',
  );
  recordDenied('POST /api/v1/contracts/{id}/renewal/{proposal}/renewal-draft');
  assert.equal(
    (await call('POST', `/contracts/${dispContractId}/renewal/${proposalId}/renewal-draft`, tokens.owner)).status,
    201,
  );
  recordSuccess('POST /api/v1/contracts/{id}/renewal/{proposal}/renewal-draft');

  // Mark disposable reserved listing as rented now that its matching active rental contract exists
  assert.equal(
    (await call('POST', `/properties/mine/${disposableListingId}/mark-rented`, tokens.owner)).status,
    204,
    'owner POST /properties/mine/:id/mark-rented',
  );
  recordSuccess('POST /api/v1/properties/mine/{id}/mark-rented');
  // Verify rented listing is no longer visible in public discovery
  assert.equal(
    (await call('GET', `/properties/${disposableListingId}`, null)).status,
    404,
    'Rented listing must return 404 on public GET /properties/:id',
  );
  disposableListingRemovedFromPublic = true;
});
} finally {
  if (disposableListingId && !disposableListingRemovedFromPublic) {
    await call('POST', `/properties/mine/${disposableListingId}/archive`, tokens.owner).catch(() => {});
  }
}

for (const op of protectedOps) {
  assert.ok(successOps.has(op) && unauthOps.has(op), op);
  assert.equal([deniedOps, isolated, utilities].filter((set) => set.has(op)).length, 1, op);
}
const allExercised = new Set([...successOps, ...deniedOps, ...invalidOps, ...unauthOps]);
const summary = {
  scope: 'Real NestJS + Supabase Auth + PostgreSQL RLS (5 synthetic actors, deduplicated OpenAPI operation accounting)',
  distinctOperationsExercised: allExercised.size,
  authorizedSuccessCount: successOps.size,
  roleOrOutsiderDenialCount: deniedOps.size,
  invalidInputCount: invalidOps.size,
  liveUnauthCount: unauthOps.size,
  isolatedOps: [...isolated].sort(),
  utilityOps: [...utilities].sort(),
  passed: results.length,
  failed: 0,
  authorizedSuccessOps: [...successOps].sort(),
  roleOrOutsiderDeniedOps: [...deniedOps].sort(),
  invalidInputOps: [...invalidOps].sort(),
  liveUnauthOps: [...unauthOps].sort(),
  checks: results,
};

const outFlag = process.argv.find((a) => a.startsWith('--write-json='));
if (outFlag) {
  writeFileSync(outFlag.slice('--write-json='.length), JSON.stringify(summary, null, 2));
}

console.log(JSON.stringify(summary, null, 2));
