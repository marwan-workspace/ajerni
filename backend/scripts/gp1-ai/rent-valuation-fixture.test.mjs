import { test } from 'node:test';
import assert from 'node:assert/strict';
import {
  estimateSyntheticRent,
  evaluateSyntheticRent,
} from './rent-valuation-fixture.mjs';

const segment = 'fixture-city-apartment';
const record = (id, areaSqM, askingRentFils, observedOn) => ({
  id,
  areaSqM,
  askingRentFils,
  observedOn,
  segment,
  synthetic: true,
});
const training = [40, 50, 60, 70, 80, 90].map((area, index) =>
  record(
    'train-' + index,
    area,
    160000 + area * 2250 + (index % 2 ? 2000 : -2000),
    '2026-10-01',
  ),
);
const holdout = [
  record('held-out-1', 45, 263000, '2026-11-01'),
  record('held-out-2', 85, 352000, '2026-11-01'),
  record('held-out-beyond-area', 140, 475000, '2026-11-01'),
];

test('fits a bounded illustrative rent estimate in JOD fils', () => {
  const estimate = estimateSyntheticRent(training, { segment, areaSqM: 75 });
  assert.equal(estimate.status, 'estimated');
  assert.equal(estimate.basis, 'synthetic_fixture');
  assert.ok(estimate.illustrativeRangeFils[0] <= estimate.estimateFils);
  assert.ok(estimate.estimateFils <= estimate.illustrativeRangeFils[1]);
});

test('returns insufficient data for sparse, unknown, and out-of-range queries', () => {
  const insufficient = { status: 'insufficient_data' };
  assert.deepEqual(
    estimateSyntheticRent(training.slice(2), { segment, areaSqM: 70 }),
    insufficient,
  );
  assert.deepEqual(
    estimateSyntheticRent(training, { segment: 'unknown', areaSqM: 70 }),
    insufficient,
  );
  assert.deepEqual(
    estimateSyntheticRent(training, { segment, areaSqM: 140 }),
    insufficient,
  );
});

test('keeps later holdout data separate and reports both errors and coverage counts', () => {
  const result = evaluateSyntheticRent(training, holdout);
  assert.equal(result.holdoutCount, 3);
  assert.equal(result.evaluatedCount, 2);
  assert.ok(result.modelMaeFils < result.baselineMaeFils);
  assert.throws(
    () => evaluateSyntheticRent(training, [training[0]]),
    TypeError,
  );
  assert.throws(
    () =>
      evaluateSyntheticRent(training, [
        { ...holdout[0], observedOn: '2026-09-01' },
      ]),
    TypeError,
  );
});

test('rejects invalid prices, dates, and nonsynthetic source rows', () => {
  for (const fields of [
    { askingRentFils: 400.5 },
    { observedOn: '2026-02-31' },
    { synthetic: false },
  ]) {
    assert.throws(
      () =>
        estimateSyntheticRent([{ ...training[0], ...fields }], {
          segment,
          areaSqM: 50,
        }),
      TypeError,
    );
  }
});
