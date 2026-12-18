import assert from 'node:assert/strict';
import test from 'node:test';

import {
  DEMO_RENTAL_PREFIX,
  validateDemoRentalItem,
} from './check-demo-rentals.mjs';

const validItem = {
  id: `${DEMO_RENTAL_PREFIX}000000000001`,
  listingPurpose: 'rent',
  monthlyRent: { amount: '245.000', currency: 'JOD' },
  title: 'One bedroom near campus · Jubeiha · غرفة نوم قرب الجامعة',
  neighborhood: 'Jubeiha',
  mapPin: { latitudeE2: 3202, longitudeE2: 3590 },
};

test('accepts neutral customer-facing bilingual synthetic rental', () => {
  assert.doesNotThrow(() => validateDemoRentalItem(validItem));
});

test('accepts legacy [Demo]-prefixed bilingual synthetic rental', () => {
  assert.doesNotThrow(() =>
    validateDemoRentalItem({
      ...validItem,
      title: `[Demo] ${validItem.title}`,
    }),
  );
});

test('rejects monolingual title', () => {
  assert.throws(() =>
    validateDemoRentalItem({
      ...validItem,
      title: 'One bedroom near campus',
    }),
  );
});

test('rejects non-3-decimal JOD amount', () => {
  assert.throws(() =>
    validateDemoRentalItem({
      ...validItem,
      monthlyRent: { amount: '245.00', currency: 'JOD' },
    }),
  );
});

test('rejects leaked private owner/address fields', () => {
  assert.throws(() =>
    validateDemoRentalItem({
      ...validItem,
      addressLine: 'Private street 1',
    }),
  );
  assert.throws(() =>
    validateDemoRentalItem({
      ...validItem,
      ownerId: 'owner-1',
    }),
  );
});

test('rejects off-grid mapPin coordinate', () => {
  assert.throws(() =>
    validateDemoRentalItem({
      ...validItem,
      mapPin: { latitudeE2: 3201, longitudeE2: 3590 },
    }),
  );
});
