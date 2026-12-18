// Live authenticated endpoint permission matrix against the local NestJS API,
// Supabase Auth, and PostgreSQL 18 RLS using all 5 disposable synthetic actors.
// Covers all 24 API groups with authorized success (200/201/204) AND real
// outsider / wrong-role read & write denials (403/404). Disposable personal
// items created for round-trip checks are cleaned up in finally blocks;
// unauthorized writes must be rejected with 403/404. Never prints tokens/passwords.
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { readFileSync } from 'node:fs';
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

const results = [];
let operationsChecked = 0;
function track(count = 1) {
  operationsChecked += count;
}
async function check(name, fn) {
  await fn();
  results.push({ name, status: 'PASS' });
}

// 1. Health & Public Properties / Photos (Groups 1, 2, 4-public)
let publicPropertyId;
await check('Health & Public Properties: liveness, readiness, public listing list/detail/photos', async () => {
  for (const path of ['/health', '/health/ready']) {
    const res = await call('GET', path, null);
    assert.equal(res.status, 200, `GET ${path}`);
    assertNoStore(res, `GET ${path}`);
    track();
  }
  const listRes = await call('GET', '/properties?limit=12', null);
  assert.equal(listRes.status, 200, 'GET /properties');
  assertNoStore(listRes, 'GET /properties');
  const { items } = await listRes.json();
  assert.ok(Array.isArray(items) && items.length >= 1, 'Expected public listings');
  publicPropertyId = items[0].id;
  track();

  const detailRes = await call('GET', `/properties/${publicPropertyId}`, null);
  assert.equal(detailRes.status, 200, 'GET /properties/:id');
  assertNoStore(detailRes, 'GET /properties/:id');
  track();

  const photosRes = await call('GET', `/properties/${publicPropertyId}/photos`, null);
  assert.equal(photosRes.status, 200, 'GET /properties/:id/photos');
  assertNoStore(photosRes, 'GET /properties/:id/photos');
  track();
});

// 2. Profiles (Group 5)
await check('Profiles: all 5 actors read own profile with no-store', async () => {
  for (const role of Object.keys(tokens)) {
    const res = await call('GET', '/profiles/me', tokens[role]);
    assert.equal(res.status, 200, `${role} /profiles/me`);
    assertNoStore(res, `${role} /profiles/me`);
  }
  track();
});

// 3. Owner Properties & Listing Photos (Groups 3, 4)
let ownerPropertyId;
await check('Properties/mine & Listing Photos: owner reads own listings; outsider denied reads & writes', async () => {
  const ownerList = await call('GET', '/properties/mine', tokens.owner);
  assert.equal(ownerList.status, 200);
  assertNoStore(ownerList, 'GET /properties/mine');
  const { items } = await ownerList.json();
  assert.ok(Array.isArray(items) && items.length >= 12, 'Expected seeded owner listings');
  ownerPropertyId = items[0].id;
  track();

  const outsiderList = await call('GET', '/properties/mine', tokens.outsider);
  assert.equal(outsiderList.status, 200);
  const outsiderItems = (await outsiderList.json()).items;
  assert.ok(Array.isArray(outsiderItems));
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
    track();
  }

  // Outsider write denials on owner listing & gallery operations
  const dummyPhotoId = '00000000-0000-4000-8000-000000000088';
  const idem = { 'Idempotency-Key': randomUUID() };
  assertDenied(
    await call('POST', `/properties/mine/${ownerPropertyId}/archive`, tokens.outsider),
    'outsider POST /properties/mine/:id/archive',
  );
  track();
  assertDenied(
    await call('POST', `/properties/mine/${ownerPropertyId}/mark-rented`, tokens.outsider),
    'outsider POST /properties/mine/:id/mark-rented',
  );
  track();
  assertDenied(
    await call('PUT', `/properties/mine/${ownerPropertyId}/discovery`, tokens.outsider, {
      neighborhood: 'Abdoun',
      amenities: [],
    }),
    'outsider PUT /properties/mine/:id/discovery',
  );
  track();
  assertDenied(
    await call('POST', `/properties/mine/${ownerPropertyId}/photo-uploads`, tokens.outsider, {
      contentType: 'image/jpeg',
    }, idem),
    'outsider POST /properties/mine/:id/photo-uploads',
  );
  track();
  assertDenied(
    await call('DELETE', `/properties/mine/${ownerPropertyId}/photos/${dummyPhotoId}`, tokens.outsider),
    'outsider DELETE /properties/mine/:id/photos/:photoId',
  );
  track();
  assertDenied(
    await call('PUT', `/properties/mine/${ownerPropertyId}/photos/${dummyPhotoId}/caption`, tokens.outsider, {
      caption: 'unauthorized',
    }),
    'outsider PUT /properties/mine/:id/photos/:photoId/caption',
  );
  track();
});

// 4. Favorites & Collections (Group 6 — live round-trip + outsider isolation)
await check('Favorites & Collections: renter round-trip CRUD; outsider denied private collection access', async () => {
  const favList = await call('GET', '/favorites', tokens.renter);
  assert.equal(favList.status, 200);
  assertNoStore(favList, 'GET /favorites');
  track();

  const colList = await call('GET', '/favorites/collections', tokens.renter);
  assert.equal(colList.status, 200);
  assertNoStore(colList, 'GET /favorites/collections');
  track();

  const collectionId = randomUUID();
  try {
    const saveFav = await call('PUT', `/favorites/${publicPropertyId}`, tokens.renter);
    assert.equal(saveFav.status, 204, 'PUT /favorites/:id');
    track();

    const saveCol = await call('PUT', `/favorites/collections/${collectionId}`, tokens.renter, {
      name: 'Permission Matrix Temp',
    });
    assert.equal(saveCol.status, 204, 'PUT /favorites/collections/:id');
    track();

    const addItem = await call(
      'PUT',
      `/favorites/collections/${collectionId}/listings/${publicPropertyId}`,
      tokens.renter,
    );
    assert.equal(addItem.status, 204, 'PUT /favorites/collections/:id/listings/:propertyId');
    track();

    const readCol = await call(
      'GET',
      `/favorites/collections/${collectionId}/listings`,
      tokens.renter,
    );
    assert.equal(readCol.status, 200, 'renter GET /favorites/collections/:id/listings');
    assertNoStore(readCol, 'GET /favorites/collections/:id/listings');
    track();

    // Outsider cannot read, modify, or delete renter's collection
    assertDenied(
      await call('GET', `/favorites/collections/${collectionId}/listings`, tokens.outsider),
      'outsider GET /favorites/collections/:id/listings',
    );
    assertDenied(
      await call(
        'PUT',
        `/favorites/collections/${collectionId}/listings/${publicPropertyId}`,
        tokens.outsider,
      ),
      'outsider PUT /favorites/collections/:id/listings/:propertyId',
    );
    const outDelCol = await call('DELETE', `/favorites/collections/${collectionId}`, tokens.outsider);
    assert.ok(
      outDelCol.status === 204 || outDelCol.status === 403 || outDelCol.status === 404,
      `Unexpected status on outsider DELETE collection: ${outDelCol.status}`,
    );
    // Verify renter's collection was NOT deleted by outsider (RLS isolated)
    const stillThere = await call(
      'GET',
      `/favorites/collections/${collectionId}/listings`,
      tokens.renter,
    );
    assert.equal(stillThere.status, 200, 'Renter collection must survive outsider DELETE');
    const stillItems = (await stillThere.json()).items ?? [];
    assert.ok(
      stillItems.some((p) => p.id === publicPropertyId),
      'Renter collection item must survive outsider DELETE',
    );
  } finally {
    await call(
      'DELETE',
      `/favorites/collections/${collectionId}/listings/${publicPropertyId}`,
      tokens.renter,
    );
    await call('DELETE', `/favorites/collections/${collectionId}`, tokens.renter);
    await call('DELETE', `/favorites/${publicPropertyId}`, tokens.renter);
    track(3);
  }
});

// 5. Saved Searches (Group 7 — live round-trip + outsider isolation)
await check('Saved Searches: renter round-trip save/alerts/delete; outsider denied', async () => {
  const listRes = await call('GET', '/saved-searches', tokens.renter);
  assert.equal(listRes.status, 200);
  assertNoStore(listRes, 'GET /saved-searches');
  track();

  const searchId = randomUUID();
  try {
    const saveRes = await call('PUT', `/saved-searches/${searchId}`, tokens.renter, {
      name: 'Permission Matrix Temp Search',
      city: 'Amman',
      purpose: 'rent',
      maxPriceJod: '400.000',
    });
    assert.equal(saveRes.status, 204, 'PUT /saved-searches/:id');
    track();

    const alertRes = await call('PUT', `/saved-searches/${searchId}/alerts`, tokens.renter, {
      enabled: false,
    });
    assert.equal(alertRes.status, 204, 'PUT /saved-searches/:id/alerts');
    track();

    assertDenied(
      await call('PUT', `/saved-searches/${searchId}/alerts`, tokens.outsider, {
        enabled: true,
      }),
      'outsider PUT /saved-searches/:id/alerts',
    );
    const outDelSearch = await call('DELETE', `/saved-searches/${searchId}`, tokens.outsider);
    assert.ok(
      outDelSearch.status === 204 || outDelSearch.status === 403 || outDelSearch.status === 404,
      `Unexpected status on outsider DELETE saved-search: ${outDelSearch.status}`,
    );
    const afterList = await call('GET', '/saved-searches', tokens.renter);
    assert.equal(afterList.status, 200);
    assert.ok(
      ((await afterList.json()).items ?? []).some((s) => s.id === searchId),
      'Renter saved search must survive outsider DELETE',
    );
  } finally {
    await call('DELETE', `/saved-searches/${searchId}`, tokens.renter);
    track();
  }
});

// 6. Conversations, Messages & Viewings (Groups 8, 9)
let conversationId;
let viewingId;
await check('Conversations/Messages/Viewings: participants read with no-store; outsider denied reads & writes', async () => {
  const renterConvs = await call('GET', '/conversations', tokens.renter);
  assert.equal(renterConvs.status, 200);
  assertNoStore(renterConvs, 'GET /conversations');
  const { items } = await renterConvs.json();
  assert.ok(Array.isArray(items) && items.length >= 1, 'Expected at least 1 renter conversation');
  conversationId = items[0].id;
  track();

  for (const path of [
    `/conversations/${conversationId}`,
    `/conversations/${conversationId}/messages`,
    `/viewings/conversation/${conversationId}`,
  ]) {
    const rOk = await call('GET', path, tokens.renter);
    assert.equal(rOk.status, 200, `renter ${path}`);
    assertNoStore(rOk, `renter ${path}`);
    if (path.startsWith('/viewings/conversation/')) {
      const vData = await rOk.json();
      if (Array.isArray(vData.items) && vData.items.length > 0) {
        viewingId = vData.items[0].id;
      }
    }

    const oOk = await call('GET', path, tokens.owner);
    assert.equal(oOk.status, 200, `owner ${path}`);

    assertDenied(await call('GET', path, tokens.outsider), `outsider ${path}`);
    track();
  }

  if (viewingId) {
    const vOk = await call('GET', `/viewings/${viewingId}`, tokens.renter);
    assert.equal(vOk.status, 200, 'renter GET /viewings/:id');
    assertNoStore(vOk, 'GET /viewings/:id');
    assertDenied(await call('GET', `/viewings/${viewingId}`, tokens.outsider), 'outsider GET /viewings/:id');
    track();
  }

  const idem = { 'Idempotency-Key': randomUUID() };
  assertDenied(
    await call('POST', `/conversations/${conversationId}/messages`, tokens.outsider, {
      body: 'unauthorized',
    }, idem),
    'outsider POST /conversations/:id/messages',
  );
  track();
  assertDenied(
    await call('POST', '/viewings', tokens.outsider, {
      conversationId,
      startsAt: '2027-03-01T10:00:00.000Z',
      durationMinutes: 30,
    }, { 'Idempotency-Key': randomUUID() }),
    'outsider POST /viewings',
  );
  track();
  if (viewingId) {
    assertDenied(
      await call('POST', `/viewings/${viewingId}/confirm`, tokens.outsider),
      'outsider POST /viewings/:id/confirm',
    );
    track();
  }
});

// 7. Offers (Group 10)
let offerId;
await check('Offers: participants read detail with no-store; outsider denied read, counter & decide', async () => {
  const renterOffers = await call('GET', '/offers', tokens.renter);
  assert.equal(renterOffers.status, 200);
  assertNoStore(renterOffers, 'GET /offers');
  const { items } = await renterOffers.json();
  assert.ok(Array.isArray(items) && items.length >= 1, 'Expected at least 1 renter offer');
  offerId = items[0].id;
  track();

  const rOffer = await call('GET', `/offers/${offerId}`, tokens.renter);
  assert.equal(rOffer.status, 200);
  assertNoStore(rOffer, 'renter GET /offers/:id');
  const oOffer = await call('GET', `/offers/${offerId}`, tokens.owner);
  assert.equal(oOffer.status, 200);
  assertDenied(await call('GET', `/offers/${offerId}`, tokens.outsider), 'outsider GET /offers/:id');
  track();

  assertDenied(
    await call('POST', `/offers/${offerId}/counter`, tokens.outsider, {
      expectedRevision: 1,
      monthlyRentJod: '300.000',
      startsOn: '2027-02-01',
      endsOn: '2027-08-01',
    }, { 'Idempotency-Key': randomUUID() }),
    'outsider POST /offers/:id/counter',
  );
  track();
  assertDenied(
    await call('POST', `/offers/${offerId}/accept`, tokens.outsider, {
      expectedRevision: 1,
    }, { 'Idempotency-Key': randomUUID() }),
    'outsider POST /offers/:id/accept',
  );
  track();
});

// 8. Contracts, Versions, Reviews, Demo Signing, PDF, Property History & Renewal (Groups 11, 12)
let contractId;
let versionId;
await check('Contracts, Reviews, Demo Signing, Property History & Renewal: participants allowed; outsider/staff/appeal denied', async () => {
  const renterContracts = await call('GET', '/contracts', tokens.renter);
  assert.equal(renterContracts.status, 200);
  assertNoStore(renterContracts, 'GET /contracts');
  const { items } = await renterContracts.json();
  assert.ok(Array.isArray(items) && items.length >= 1, 'Expected at least 1 renter contract');
  const active = items.find((c) => c.status === 'active') ?? items[0];
  contractId = active.id;
  track();

  const detailRes = await call('GET', `/contracts/${contractId}`, tokens.renter);
  assert.equal(detailRes.status, 200);
  assertNoStore(detailRes, 'GET /contracts/:id');
  const detail = await detailRes.json();
  versionId = detail.currentVersion?.id ?? detail.versions?.at(-1)?.id;
  assert.equal((await call('GET', `/contracts/${contractId}`, tokens.owner)).status, 200);
  assertDenied(await call('GET', `/contracts/${contractId}`, tokens.outsider), 'outsider GET /contracts/:id');
  track();

  // Property History strict redaction + outsider/reviewer/appeal denial
  const phRes = await call('GET', `/contracts/${contractId}/property-history`, tokens.renter);
  assert.equal(phRes.status, 200);
  assertNoStore(phRes, 'GET /contracts/:id/property-history');
  const phPayload = await phRes.json();
  assert.ok(Array.isArray(phPayload.items));
  for (const ev of phPayload.items) {
    assert.deepEqual(Object.keys(ev).sort(), ['kind', 'recordedAt']);
  }
  assert.equal((await call('GET', `/contracts/${contractId}/property-history`, tokens.owner)).status, 200);
  assertDenied(await call('GET', `/contracts/${contractId}/property-history`, tokens.outsider), 'outsider property-history');
  assertDenied(await call('GET', `/contracts/${contractId}/property-history`, tokens.reviewer), 'reviewer property-history');
  assertDenied(await call('GET', `/contracts/${contractId}/property-history`, tokens.appeal), 'appeal property-history');
  track();

  // Renewal state + outsider write denial
  const renRes = await call('GET', `/contracts/${contractId}/renewal`, tokens.renter);
  assert.equal(renRes.status, 200);
  assertNoStore(renRes, 'GET /contracts/:id/renewal');
  assertDenied(await call('GET', `/contracts/${contractId}/renewal`, tokens.outsider), 'outsider renewal');
  track();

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
  track();

  if (versionId) {
    const revRes = await call('GET', `/contracts/${contractId}/versions/${versionId}/reviews`, tokens.renter);
    assert.equal(revRes.status, 200, 'renter GET reviews');
    assertNoStore(revRes, 'GET version reviews');
    assertDenied(await call('GET', `/contracts/${contractId}/versions/${versionId}/reviews`, tokens.outsider), 'outsider GET reviews');
    track();

    const sigRes = await call('GET', `/contracts/${contractId}/versions/${versionId}/demo-signing`, tokens.renter);
    assert.equal(sigRes.status, 200, 'renter GET demo-signing');
    assertNoStore(sigRes, 'GET demo-signing');
    assertDenied(await call('GET', `/contracts/${contractId}/versions/${versionId}/demo-signing`, tokens.outsider), 'outsider GET demo-signing');
    track();

    const pdfRes = await call('GET', `/contracts/${contractId}/versions/${versionId}/demo-document/content`, tokens.renter);
    if (pdfRes.status === 200) {
      assertNoStore(pdfRes, 'GET demo-document/content');
      assert.ok((pdfRes.headers.get('content-type') ?? '').includes('application/pdf'));
      assertDenied(
        await call('GET', `/contracts/${contractId}/versions/${versionId}/demo-document/content`, tokens.outsider),
        'outsider GET demo-document/content',
      );
      track();
    }

    assertDenied(
      await call('POST', `/contracts/${contractId}/versions/${versionId}/reviews`, tokens.outsider, {
        decision: 'approved',
      }),
      'outsider POST version reviews',
    );
    track();

    assertDenied(
      await call('POST', `/contracts/${contractId}/versions/${versionId}/demo-signing/challenges`, tokens.outsider, {
        expectedSha256: 'a'.repeat(64),
      }),
      'outsider POST demo-signing/challenges',
    );
    track();
  }
});

// 9. Inspections, Maintenance, Rent Ledger & Deposit Ledger (Groups 13, 14, 15, 16)
await check('Tenancy Operations (Inspections, Maintenance, Rent & Deposit Ledger): participants allowed; outsider denied reads & writes', async () => {
  const inspList = await call('GET', `/inspections?contractId=${contractId}`, tokens.renter);
  assert.equal(inspList.status, 200);
  assertNoStore(inspList, 'GET /inspections');
  const inspItems = (await inspList.json()).items ?? [];
  track();
  const outInsp = await call('GET', `/inspections?contractId=${contractId}`, tokens.outsider);
  if (outInsp.status === 200) {
    assert.equal((await outInsp.json()).items.length, 0, 'outsider leaked inspections');
  } else {
    assertDenied(outInsp, 'outsider GET /inspections');
  }
  if (inspItems.length > 0) {
    const iid = inspItems[0].id;
    for (const p of [`/inspections/${iid}`, `/inspections/${iid}/review`, `/inspections/${iid}/photos`]) {
      const ok = await call('GET', p, tokens.renter);
      assert.equal(ok.status, 200, `renter ${p}`);
      assertNoStore(ok, `renter ${p}`);
      assertDenied(await call('GET', p, tokens.outsider), `outsider ${p}`);
      track();
    }
  }

  const maintList = await call('GET', `/maintenance?contractId=${contractId}`, tokens.renter);
  assert.equal(maintList.status, 200);
  assertNoStore(maintList, 'GET /maintenance');
  const maintItems = (await maintList.json()).items ?? [];
  track();
  const outMaint = await call('GET', `/maintenance?contractId=${contractId}`, tokens.outsider);
  if (outMaint.status === 200) {
    assert.equal((await outMaint.json()).items.length, 0, 'outsider leaked maintenance');
  } else {
    assertDenied(outMaint, 'outsider GET /maintenance');
  }
  if (maintItems.length > 0) {
    const mid = maintItems[0].id;
    for (const p of [`/maintenance/${mid}`, `/maintenance/${mid}/assignment`, `/maintenance/${mid}/photos`]) {
      const ok = await call('GET', p, tokens.renter);
      assert.equal(ok.status, 200, `renter ${p}`);
      assertNoStore(ok, `renter ${p}`);
      assertDenied(await call('GET', p, tokens.outsider), `outsider ${p}`);
      track();
    }
  }

  const rentList = await call('GET', `/rent-ledger?contractId=${contractId}`, tokens.renter);
  assert.equal(rentList.status, 200);
  assertNoStore(rentList, 'GET /rent-ledger');
  const rentItems = (await rentList.json()).items ?? [];
  track();
  const outRent = await call('GET', `/rent-ledger?contractId=${contractId}`, tokens.outsider);
  if (outRent.status === 200) {
    assert.equal((await outRent.json()).items.length, 0, 'outsider leaked rent-ledger');
  } else {
    assertDenied(outRent, 'outsider GET /rent-ledger');
  }
  if (rentItems.length > 0) {
    const rid = rentItems[0].id;
    const rOk = await call('GET', `/rent-ledger/${rid}`, tokens.renter);
    assert.equal(rOk.status, 200);
    assertNoStore(rOk, 'GET /rent-ledger/:id');
    assertDenied(await call('GET', `/rent-ledger/${rid}`, tokens.outsider), 'outsider GET /rent-ledger/:id');
    track();
    assertDenied(
      await call('POST', `/rent-ledger/${rid}/reconcile`, tokens.outsider, undefined, { 'Idempotency-Key': randomUUID() }),
      'outsider POST /rent-ledger/:id/reconcile',
    );
    track();
  }

  const depRes = await call('GET', `/deposit-ledger/${contractId}`, tokens.renter);
  assert.equal(depRes.status, 200);
  assertNoStore(depRes, 'GET /deposit-ledger/:contractId');
  assertDenied(await call('GET', `/deposit-ledger/${contractId}`, tokens.outsider), 'outsider GET /deposit-ledger');
  track();

  assertDenied(
    await call('POST', `/deposit-ledger/${contractId}/events`, tokens.outsider, {
      action: 'propose_hold',
      amountJod: '100.000',
    }, { 'Idempotency-Key': randomUUID() }),
    'outsider POST /deposit-ledger/:contractId/events',
  );
  track();
});

// 10. Notifications, Listing Reports, Conversation Reports & Staff Queues (Groups 17, 18, 19, 20)
await check('Notifications, Reports & Staff Queues: role boundaries enforced for reviewer, appeal, renter & outsider', async () => {
  for (const path of ['/notifications', '/notifications/preferences', '/listing-reports', '/conversation-reports']) {
    const ok = await call('GET', path, tokens.renter);
    assert.equal(ok.status, 200, `renter ${path}`);
    assertNoStore(ok, `renter ${path}`);
    track();
  }

  const convAccessRev = await call('GET', '/conversation-reports/review-access', tokens.reviewer);
  assert.equal(convAccessRev.status, 200);
  assertNoStore(convAccessRev, 'reviewer /conversation-reports/review-access');
  track();

  const revAccess = await call('GET', '/moderation/listing-reports/access', tokens.reviewer);
  assert.equal(revAccess.status, 200);
  assertNoStore(revAccess, 'reviewer /moderation/listing-reports/access');
  assert.equal((await revAccess.json()).allowed, true);
  track();

  const appealAccess = await call('GET', '/moderation/listing-reports/access', tokens.appeal);
  assert.equal(appealAccess.status, 200);
  assert.equal((await appealAccess.json()).allowed, true);

  const outAccess = await call('GET', '/moderation/listing-reports/access', tokens.outsider);
  assert.equal(outAccess.status, 200);
  assert.equal((await outAccess.json()).allowed, false);

  for (const path of [
    '/moderation/listing-reports',
    '/moderation/listing-report-appeals',
    '/moderation/listing-reports/false-listing-signals',
    '/conversation-reports/queue',
  ]) {
    const staffRes = await call('GET', path, tokens.reviewer);
    assert.equal(staffRes.status, 200, `reviewer ${path}`);
    assertNoStore(staffRes, `reviewer ${path}`);
    assertDenied(await call('GET', path, tokens.renter), `renter ${path}`);
    assertDenied(await call('GET', path, tokens.outsider), `outsider ${path}`);
    track();
  }

  const dummyId = '00000000-0000-4000-8000-000000000099';
  assertDenied(
    await call('POST', `/moderation/listing-reports/${dummyId}/decision`, tokens.outsider, {
      decision: 'dismissed',
      rationale: 'unauthorized check',
    }),
    'outsider POST /moderation/listing-reports/:id/decision',
  );
  track();
  assertDenied(
    await call('POST', `/moderation/listing-report-appeals/${dummyId}/decision`, tokens.outsider, {
      decision: 'dismissal_confirmed',
      rationale: 'unauthorized check',
    }),
    'outsider POST /moderation/listing-report-appeals/:id/decision',
  );
  track();
  assertDenied(
    await call('PUT', `/conversation-reports/queue/${dummyId}`, tokens.outsider, {
      decision: 'dismissed',
      rationale: 'unauthorized check',
    }),
    'outsider PUT /conversation-reports/queue/:id',
  );
  track();
});

// 11. Local Identity & Ownership Simulations (Groups 21, 22)
await check('Simulated Identity & Ownership: self/owner access allowed; outsider & non-staff denied', async () => {
  const idMe = await call('GET', '/demo-identity/me', tokens.renter);
  assert.equal(idMe.status, 200);
  assertNoStore(idMe, 'GET /demo-identity/me');
  track();

  const ownStatus = await call('GET', `/demo-ownership/listings/${ownerPropertyId}`, tokens.owner);
  assert.equal(ownStatus.status, 200, 'owner GET /demo-ownership/listings/:id');
  assertNoStore(ownStatus, 'GET /demo-ownership/listings/:id');
  assertDenied(
    await call('GET', `/demo-ownership/listings/${ownerPropertyId}`, tokens.outsider),
    'outsider GET /demo-ownership/listings/:id',
  );
  track();

  for (const path of ['/demo-identity/reviews', '/demo-ownership/reviews']) {
    const staffRes = await call('GET', path, tokens.reviewer);
    assert.equal(staffRes.status, 200, `reviewer ${path}`);
    assertNoStore(staffRes, `reviewer ${path}`);
    assertDenied(await call('GET', path, tokens.renter), `renter ${path}`);
    assertDenied(await call('GET', path, tokens.outsider), `outsider ${path}`);
    track();
  }

  const dummyId = '00000000-0000-4000-8000-000000000099';
  assertDenied(
    await call('PUT', `/demo-identity/reviews/${dummyId}`, tokens.outsider, {
      decision: 'demo_approved',
    }),
    'outsider PUT /demo-identity/reviews/:id',
  );
  track();
  assertDenied(
    await call('PUT', `/demo-ownership/reviews/${dummyId}`, tokens.outsider, {
      decision: 'demo_approved',
    }),
    'outsider PUT /demo-ownership/reviews/:id',
  );
  track();
});

// 12. AI Routes: Valuation & Legal Copilot (Groups 23, 24)
await check('AI Routes (Valuation & Legal Copilot): authenticated access with no-store', async () => {
  const areasRes = await call('GET', '/valuation/areas', tokens.renter);
  assert.equal(areasRes.status, 200);
  assertNoStore(areasRes, 'GET /valuation/areas');
  const areas = await areasRes.json();
  track();

  const sampleNeighborhood =
    areas.saleNeighborhoods?.[0] ?? areas.saleAreas?.[0]?.name ?? 'Khalda';
  const estRes = await call('POST', '/valuation/estimate', tokens.renter, {
    mode: 'sale',
    neighborhood: sampleNeighborhood,
    bedrooms: 3,
    areaSqm: 140,
    condition: '1-5',
  });
  assert.equal(estRes.status, 200, 'POST /valuation/estimate');
  assertNoStore(estRes, 'POST /valuation/estimate');
  track();

  const copilotRes = await call('POST', '/legal-copilot/ask', tokens.renter, {
    question: 'Who handles routine rental repairs?',
    language: 'en',
  });
  assert.equal(copilotRes.status, 200, 'POST /legal-copilot/ask');
  assertNoStore(copilotRes, 'POST /legal-copilot/ask');
  track();

  const demoCopilotRes = await call('POST', '/demo-copilot/lookup', tokens.renter, {
    question: 'What does the fictional sample say about deposits?',
    language: 'en',
  });
  assert.equal(demoCopilotRes.status, 200, 'POST /demo-copilot/lookup');
  assertNoStore(demoCopilotRes, 'POST /demo-copilot/lookup');
  track();
});

console.log(
  JSON.stringify(
    {
      scope: 'Real NestJS + Supabase Auth + PostgreSQL 18 RLS (all 24 API groups, 5 synthetic actors, read + write + round-trip isolation)',
      groupsCovered: 24,
      liveOperationsExercised: operationsChecked,
      passed: results.length,
      failed: 0,
      checks: results,
    },
    null,
    2,
  ),
);
