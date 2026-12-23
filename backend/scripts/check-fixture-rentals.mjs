// Exercise the real public REST projection. Only use on a fresh local seed
// or before reserving these listing IDs for a rehearsal.
import assert from 'node:assert/strict';
import { pathToFileURL } from 'node:url';

export const FIXTURE_RENTAL_PREFIX = '00dd7600-4452-4000-8000-';
export const EXPECTED_FIXTURE_RENTAL_IDS = Array.from(
  { length: 12 },
  (_, index) => `${FIXTURE_RENTAL_PREFIX}${String(index + 1).padStart(12, '0')}`,
);

/**
 * Validates one public synthetic rental projection.
 * Identifies synthetic inventory by its deterministic UUID prefix rather than
 * requiring a visible "[Demo]" prefix in customer-facing titles, while still
 * enforcing bilingual titles, 3-decimal JOD precision, and public-only fields.
 */
export function validateSimulatedRentalItem(item) {
  assert.ok(
    typeof item?.id === 'string' && item.id.startsWith(FIXTURE_RENTAL_PREFIX),
    `Expected synthetic rental ID with prefix ${FIXTURE_RENTAL_PREFIX}`,
  );
  assert.equal(item.listingPurpose, 'rent');
  assert.equal(item.monthlyRent?.currency, 'JOD');
  assert.match(String(item.monthlyRent?.amount ?? ''), /^\d+\.\d{3}$/);
  assert.equal(typeof item.title, 'string');
  assert.ok(item.title.trim().length > 0, 'Title must be non-empty');
  assert.match(item.title, /[A-Za-z]/, 'Title must include English text');
  assert.match(item.title, /[ء-ي]/u, 'Title must include Arabic text');
  assert.ok(
    !Object.keys(item).some((k) =>
      /address|^latitude|^longitude|owner/i.test(k),
    ),
    'Public listing projection must not expose private owner/address/exact coords',
  );
  if (item.mapPin) {
    assert.deepEqual(Object.keys(item.mapPin).sort(), [
      'latitudeE2',
      'longitudeE2',
    ]);
    assert.equal(item.mapPin.latitudeE2 % 2, 0);
    assert.equal(item.mapPin.longitudeE2 % 2, 0);
  }
}

async function list(params) {
  const route = new URL('http://127.0.0.1:3000/api/v1/properties');
  route.search = new URLSearchParams({ purpose: 'rent', limit: 5, ...params });
  const results = [];
  const cursors = new Set();
  for (;;) {
    const r = await fetch(route, {
      redirect: 'error',
      signal: AbortSignal.timeout(8000),
    });
    assert.equal(r.status, 200);
    const { items, nextCursor } = await r.json();
    for (const item of items.filter((x) => x.id.startsWith(FIXTURE_RENTAL_PREFIX))) {
      validateSimulatedRentalItem(item);
      results.push(item);
    }
    if (!nextCursor) return results;
    assert.ok(!cursors.has(nextCursor) && cursors.size < 100);
    cursors.add(nextCursor);
    route.searchParams.set('cursor', nextCursor);
  }
}

async function main() {
  const all = await list({});
  assert.equal(all.length, 12);
  assert.deepEqual(
    all.map((x) => x.id).sort(),
    EXPECTED_FIXTURE_RENTAL_IDS,
  );
  assert.equal(new Set(all.map((x) => x.neighborhood)).size, 6);
  const pinned = await list({
    centerLatitudeE2: 3196,
    centerLongitudeE2: 3590,
    radiusKm: 20,
  });
  assert.equal(pinned.length, 10);
  for (const item of all) {
    assert.equal(
      pinned.some((p) => p.id === item.id),
      !!item.mapPin,
    );
  }
  const inexpensive = await list({ amenities: 'furnished', maxPriceJod: '350' });
  assert.deepEqual(inexpensive.map((x) => x.monthlyRent.amount).sort(), [
    '245.000',
    '285.000',
    '340.000',
    '350.000',
  ]);
  const combo = await list({
    neighborhood: 'khalda',
    amenities: 'parking,elevator',
    maxPriceJod: '400',
  });
  assert.equal(combo.length, 1);
  assert.equal(combo[0].monthlyRent.amount, '375.000');
  console.log(
    'Verified 12 synthetic rentals across 6 areas, 10 approximate pins, pagination, public fields, JOD and combined filters.',
  );
}

if (
  process.argv[1] &&
  import.meta.url === pathToFileURL(process.argv[1]).href
) {
  await main();
}
