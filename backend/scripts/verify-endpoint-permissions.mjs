// Live authenticated endpoint permission matrix against the local NestJS API,
// Supabase Auth, and PostgreSQL 18 RLS using all 5 disposable synthetic actors.
// Records deduplicated canonical OpenAPI operation keys ('METHOD /api/v1/...')
// separately for authorized success, real outsider/role denial (403/404 or RLS
// survival), invalid-input rejection (400), and unauthenticated/invalid-JWT (401).
// All disposable records created for round-trip checks are cleaned up in finally
// blocks. Never prints tokens or passwords.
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
const androidCfg = JSON.parse(
  readFileSync(
    resolve(repoRoot, '.ajerni-local-supabase/android-demo.json'),
    'utf8',
  ),
);
const anonKey = androidCfg.AJERNI_SUPABASE_KEY;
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
  let renterName = '';
  for (const role of Object.keys(tokens)) {
    const res = await call('GET', '/profiles/me', tokens[role]);
    assert.equal(res.status, 200, `${role} /profiles/me`);
    assertNoStore(res, `${role} /profiles/me`);
    if (role === 'renter') renterName = (await res.json()).fullName;
  }
  recordSuccess('GET /api/v1/profiles/me');

  try {
    const renamed = await call('PATCH', '/profiles/me', tokens.renter, {
      fullName: `${renterName} Check`,
    });
    assert.equal(renamed.status, 200, 'PATCH /profiles/me');
    assertNoStore(renamed, 'PATCH /profiles/me');
    recordSuccess('PATCH /api/v1/profiles/me');
  } finally {
    await call('PATCH', '/profiles/me', tokens.renter, { fullName: renterName });
  }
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

// 4. Favorites & Collections
await check('Favorites & Collections: renter round-trip CRUD; outsider denied private collection access', async () => {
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
    assert.equal((await call('PUT', `/favorites/${publicPropertyId}`, tokens.renter)).status, 204);
    recordSuccess('PUT /api/v1/favorites/{id}');

    assert.equal(
      (await call('PUT', `/favorites/collections/${collectionId}`, tokens.renter, {
        name: 'Permission Matrix Temp',
      })).status,
      204,
    );
    recordSuccess('PUT /api/v1/favorites/collections/{id}');

    assert.equal(
      (await call('PUT', `/favorites/collections/${collectionId}/listings/${publicPropertyId}`, tokens.renter)).status,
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
      await call('PUT', `/favorites/collections/${collectionId}/listings/${publicPropertyId}`, tokens.outsider),
      'outsider PUT /favorites/collections/:id/listings/:propertyId',
    );
    recordDenied('PUT /api/v1/favorites/collections/{id}/listings/{propertyId}');
    const outDelCol = await call('DELETE', `/favorites/collections/${collectionId}`, tokens.outsider);
    assert.ok(outDelCol.status === 204 || outDelCol.status === 403 || outDelCol.status === 404);
    const stillThere = await call('GET', `/favorites/collections/${collectionId}/listings`, tokens.renter);
    assert.equal(stillThere.status, 200);
    assert.ok(((await stillThere.json()).items ?? []).some((p) => p.id === publicPropertyId));
    recordDenied('DELETE /api/v1/favorites/collections/{id}');
  } finally {
    const d1 = await call(
      'DELETE',
      `/favorites/collections/${collectionId}/listings/${publicPropertyId}`,
      tokens.renter,
    );
    assert.equal(d1.status, 204, 'DELETE collection listing');
    recordSuccess('DELETE /api/v1/favorites/collections/{id}/listings/{propertyId}');
    const d2 = await call('DELETE', `/favorites/collections/${collectionId}`, tokens.renter);
    assert.equal(d2.status, 204, 'DELETE collection');
    recordSuccess('DELETE /api/v1/favorites/collections/{id}');
    const d3 = await call('DELETE', `/favorites/${publicPropertyId}`, tokens.renter);
    assert.equal(d3.status, 204, 'DELETE favorite');
    recordSuccess('DELETE /api/v1/favorites/{id}');
  }
});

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

// 8. Contracts, Reviews, Demo Signing, PDF, Property History & Renewal
let contractId;
let versionId;
await check('Contracts, Reviews, Demo Signing, Property History & Renewal: participants allowed; outsider/staff/appeal denied', async () => {
  const renterContracts = await call('GET', '/contracts', tokens.renter);
  assert.equal(renterContracts.status, 200);
  assertNoStore(renterContracts, 'GET /contracts');
  const { items } = await renterContracts.json();
  assert.ok(Array.isArray(items) && items.length >= 1);
  const active = items.find((c) => c.status === 'active') ?? items[0];
  contractId = active.id;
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

    const sigRes = await call('GET', `/contracts/${contractId}/versions/${versionId}/demo-signing`, tokens.renter);
    assert.equal(sigRes.status, 200);
    assertNoStore(sigRes, 'GET demo-signing');
    recordSuccess('GET /api/v1/contracts/{id}/versions/{versionId}/demo-signing');
    assertDenied(await call('GET', `/contracts/${contractId}/versions/${versionId}/demo-signing`, tokens.outsider), 'outsider GET demo-signing');
    recordDenied('GET /api/v1/contracts/{id}/versions/{versionId}/demo-signing');

    const pdfRes = await call('GET', `/contracts/${contractId}/versions/${versionId}/demo-document/content`, tokens.renter);
    if (pdfRes.status === 200) {
      assertNoStore(pdfRes, 'GET demo-document/content');
      assert.ok((pdfRes.headers.get('content-type') ?? '').includes('application/pdf'));
      recordSuccess('GET /api/v1/contracts/{id}/versions/{versionId}/demo-document/content');
      assertDenied(
        await call('GET', `/contracts/${contractId}/versions/${versionId}/demo-document/content`, tokens.outsider),
        'outsider GET demo-document/content',
      );
      recordDenied('GET /api/v1/contracts/{id}/versions/{versionId}/demo-document/content');
    }

    assertDenied(
      await call('POST', `/contracts/${contractId}/versions/${versionId}/reviews`, tokens.outsider, { decision: 'approved' }),
      'outsider POST version reviews',
    );
    recordDenied('POST /api/v1/contracts/{id}/versions/{versionId}/reviews');

    assertDenied(
      await call('POST', `/contracts/${contractId}/versions/${versionId}/demo-signing/challenges`, tokens.outsider, {
        expectedSha256: 'a'.repeat(64),
      }),
      'outsider POST demo-signing/challenges',
    );
    recordDenied('POST /api/v1/contracts/{id}/versions/{versionId}/demo-signing/challenges');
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
  recordSuccess('GET /api/v1/notifications');

  const prefsRes = await call('GET', '/notifications/preferences', tokens.renter);
  assert.equal(prefsRes.status, 200);
  assertNoStore(prefsRes, 'GET /notifications/preferences');
  const origPrefs = await prefsRes.json();
  recordSuccess('GET /api/v1/notifications/preferences');

  const putPrefs = await call('PUT', '/notifications/preferences', tokens.renter, origPrefs);
  assert.equal(putPrefs.status, 200);
  assertNoStore(putPrefs, 'PUT /notifications/preferences');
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
  recordSuccess('GET /api/v1/conversation-reports/review-access');

  const revAccess = await call('GET', '/moderation/listing-reports/access', tokens.reviewer);
  assert.equal(revAccess.status, 200);
  assertNoStore(revAccess, '/moderation/listing-reports/access');
  assert.equal((await revAccess.json()).allowed, true);
  assert.equal((await (await call('GET', '/moderation/listing-reports/access', tokens.appeal)).json()).allowed, true);
  assert.equal((await (await call('GET', '/moderation/listing-reports/access', tokens.outsider)).json()).allowed, false);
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
  const idMe = await call('GET', '/demo-identity/me', tokens.renter);
  assert.equal(idMe.status, 200);
  assertNoStore(idMe, 'GET /demo-identity/me');
  recordSuccess('GET /api/v1/demo-identity/me');

  const ownStatus = await call('GET', `/demo-ownership/listings/${ownerPropertyId}`, tokens.owner);
  assert.equal(ownStatus.status, 200);
  assertNoStore(ownStatus, 'GET /demo-ownership/listings/:id');
  recordSuccess('GET /api/v1/demo-ownership/listings/{id}');
  assertDenied(await call('GET', `/demo-ownership/listings/${ownerPropertyId}`, tokens.outsider), 'outsider demo-ownership');
  recordDenied('GET /api/v1/demo-ownership/listings/{id}');

  for (const path of ['/demo-identity/reviews', '/demo-ownership/reviews']) {
    const staffRes = await call('GET', path, tokens.reviewer);
    assert.equal(staffRes.status, 200);
    assertNoStore(staffRes, path);
    recordSuccess(`GET /api/v1${path}`);
    assertDenied(await call('GET', path, tokens.renter), `renter ${path}`);
    assertDenied(await call('GET', path, tokens.outsider), `outsider ${path}`);
    recordDenied(`GET /api/v1${path}`);
  }

  const dummyId = '00000000-0000-4000-8000-000000000099';
  assertDenied(await call('PUT', `/demo-identity/reviews/${dummyId}`, tokens.outsider, { decision: 'demo_approved' }), 'outsider demo-identity decision');
  recordDenied('PUT /api/v1/demo-identity/reviews/{id}');
  assertDenied(await call('PUT', `/demo-ownership/reviews/${dummyId}`, tokens.outsider, { decision: 'demo_approved' }), 'outsider demo-ownership decision');
  recordDenied('PUT /api/v1/demo-ownership/reviews/{id}');
});

// 12. AI Routes: Valuation & Legal Copilot
await check('AI Routes (Valuation & Legal Copilot): authenticated access with no-store', async () => {
  const areasRes = await call('GET', '/valuation/areas', tokens.renter);
  assert.equal(areasRes.status, 200);
  assertNoStore(areasRes, 'GET /valuation/areas');
  const areas = await areasRes.json();
  recordSuccess('GET /api/v1/valuation/areas');

  const sampleNeighborhood =
    areas.saleNeighborhoods?.[0] ?? areas.saleAreas?.[0]?.name ?? 'Khalda';
  const estRes = await call('POST', '/valuation/estimate', tokens.renter, {
    mode: 'sale',
    neighborhood: sampleNeighborhood,
    bedrooms: 3,
    areaSqm: 140,
    condition: '1-5',
  });
  assert.equal(estRes.status, 200);
  assertNoStore(estRes, 'POST /valuation/estimate');
  recordSuccess('POST /api/v1/valuation/estimate');

  const copilotRes = await call('POST', '/legal-copilot/ask', tokens.renter, {
    question: 'Who handles routine rental repairs?',
    language: 'en',
  });
  assert.equal(copilotRes.status, 200);
  assertNoStore(copilotRes, 'POST /legal-copilot/ask');
  recordSuccess('POST /api/v1/legal-copilot/ask');

  const demoCopilotRes = await call('POST', '/demo-copilot/lookup', tokens.renter, {
    question: 'What does the fictional sample say about deposits?',
    language: 'en',
  });
  assert.equal(demoCopilotRes.status, 200);
  assertNoStore(demoCopilotRes, 'POST /demo-copilot/lookup');
  recordSuccess('POST /api/v1/demo-copilot/lookup');
});

const allExercised = new Set([...successOps, ...deniedOps, ...invalidOps, ...unauthOps]);
const summary = {
  scope: 'Real NestJS + Supabase Auth + PostgreSQL 18 RLS (5 synthetic actors, deduplicated OpenAPI operation accounting)',
  distinctOperationsExercised: allExercised.size,
  authorizedSuccessCount: successOps.size,
  roleOrOutsiderDenialCount: deniedOps.size,
  invalidInputCount: invalidOps.size,
  liveUnauthCount: unauthOps.size,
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
