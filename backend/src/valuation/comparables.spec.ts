import { localComparables, rangesFor } from './comparables';
import type { MarketInput } from './property-valuation';

const query: MarketInput = {
  mode: 'reference',
  neighborhood: 'Test',
  bedrooms: 2,
};
const cell = {
  area: 'Test',
  bedrooms: 2,
  billing: 'yearly',
  count: 8,
  asOf: '2025-01-02',
  low: 250000,
  mid: 333333,
  high: 450001,
};

it('returns only approved aggregate fields in JOD, latest per period', () => {
  const output = rangesFor(
    [
      { ...cell, asOf: '2025-01-01' },
      { ...cell, private: true },
      { ...cell, billing: 'monthly' },
      { ...cell, bedrooms: 3 },
      { ...cell, area: 'Other' },
    ],
    query,
  );
  expect(output).toHaveLength(2);
  expect(output[0]).toEqual({
    asOf: cell.asOf,
    billing: 'yearly',
    count: 8,
    lowerJod: 250,
    medianJod: 333.333,
    upperJod: 450.001,
  });
  expect(output[1].billing).toBe('monthly');
});

it('never supplements individual estimates or serves ambiguous cells', () => {
  expect(rangesFor([cell], { ...query, mode: 'rent' })).toEqual([]);
  expect(rangesFor([cell], { ...query, mode: 'sale' })).toEqual([]);
  expect(rangesFor([cell, cell], query)).toEqual([]);
  for (const bad of [
    { count: 7 },
    { mid: 500000 },
    { low: -1 },
    { asOf: '2025-02-29' },
    { billing: 'daily' },
  ]) {
    expect(rangesFor([{ ...cell, ...bad }], query)).toEqual([]);
  }
  expect(
    localComparables({
      NODE_ENV: 'production',
      AJERNI_LOCAL_SUPABASE: 'true',
      SUPABASE_URL: 'http://127.0.0.1:54321',
    }),
  ).toBeUndefined();
});
