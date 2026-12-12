import {
  availableAreas,
  predict,
  type Snapshot,
  type MarketInput,
} from './market';
const s: Snapshot = {
  revision: 'demo',
  models: {
    sale: {
      kind: 'sale',
      asOf: '2026-11-01',
      metrics: {
        supported: 30,
        testRows: 40,
        coveragePercent: 70,
        maeJod: 3200,
        baselineMaeJod: 5200,
      },
      radius: 0.2,
      weights: {
        bias: Math.log(500),
        area: 0,
        'district:Test': 0,
        'condition:new': 0,
        'rooms:2': 0,
      },
      segments: {
        Test: {
          count: 10,
          minArea: 70,
          maxArea: 120,
          rooms: [2],
          conditions: ['new'],
        },
      },
    },
  },
  index: {
    asOf: '2026-10-10',
    entries: [{ area: 'Test', bedrooms: 2, median: 300, count: 9 }],
  },
};
const input = {
  mode: 'sale',
  neighborhood: 'Test',
  bedrooms: 2,
  condition: 'new',
  areaSqm: 100,
} satisfies MarketInput;
test('apartment total and empirical range stay distinct from rent', () => {
  expect(predict(s, input)).toMatchObject({
    status: 'estimate',
    jod: 50000,
    lowerJod: 40936,
    upperJod: 61071,
  });
  expect(predict(s, { ...input, mode: 'rent' }).status).toBe(
    'insufficient_data',
  );
  expect(
    predict(s, { neighborhood: 'Test', bedrooms: 2, mode: 'reference' }),
  ).toMatchObject({ status: 'benchmark', jod: 300 });
  expect(availableAreas(s)).toHaveLength(2);
  expect(availableAreas(null)).toEqual([]);
});
test('fail closed on missing, sparse or unsupported evidence', () => {
  for (const change of [
    { bedrooms: 1 },
    { areaSqm: 121 },
    { condition: '1-5' },
    { neighborhood: 'constructor' },
    { neighborhood: 'Other' },
  ]) {
    expect(predict(s, { ...input, ...change }).status).toBe(
      'insufficient_data',
    );
  }
  expect(predict(null, input).status).toBe('insufficient_data');
  const weak = structuredClone(s);
  weak.models.sale!.metrics.maeJod = 5500;
  expect(predict(weak, input).status).toBe('insufficient_data');
});
