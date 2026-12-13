// Exercise the real public REST projection. Only use on a fresh local seed
// or before reserving these listing IDs for a rehearsal.
import assert from 'node:assert/strict';

const prefix = '00dd7600-4452-4000-8000-';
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
    for (const item of items.filter((x) => x.id.startsWith(prefix))) {
      assert.equal(item.listingPurpose, 'rent');
      assert.equal(item.monthlyRent.currency, 'JOD');
      assert.match(item.title, /^\[Demo\].*[ء-ي]/u);
      assert.ok(
        !Object.keys(item).some((k) =>
          /address|^latitude|^longitude|owner/i.test(k),
        ),
      );
      results.push(item);
    }
    if (!nextCursor) return results;
    assert.ok(!cursors.has(nextCursor) && cursors.size < 100);
    cursors.add(nextCursor);
    route.searchParams.set('cursor', nextCursor);
  }
}
const all = await list({});
assert.equal(all.length, 12);
assert.equal(new Set(all.map((x) => x.id)).size, 12);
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
  if (item.mapPin) {
    assert.deepEqual(Object.keys(item.mapPin).sort(), [
      'latitudeE2',
      'longitudeE2',
    ]);
    assert.equal(item.mapPin.latitudeE2 % 2, 0);
    assert.equal(item.mapPin.longitudeE2 % 2, 0);
  }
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
