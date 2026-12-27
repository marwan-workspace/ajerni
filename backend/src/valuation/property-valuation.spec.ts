import {
  availableAreas,
  predict,
  type Snapshot,
  type MarketInput,
} from './property-valuation';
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
const curve = Array.from({ length: 17 }, (_, i) => 40000 + 2000 * i);
const basicSale = {
  version: 1 as const,
  radius: 0.3,
  typicalRadius: 0.1,
  metrics: {
    ...s.models.sale!.metrics,
    maeJod: 2400,
    coveragePercent: 80,
    typicalCoveragePercent: 51,
  },
  curves: { 'Test|2|new': curve },
};

describe('sale estimates without optional details', () => {
  const snapshot = structuredClone(s);
  snapshot.models.sale!.basicSale = basicSale;
  const sales = [90, 95, 100, 105, 110].map((size) => [
    'Test',
    size,
    2,
    'new',
    size * 500,
    {},
  ]);

  it('interpolates JOD over log area and uses the basic ranges and evaluation', () => {
    expect(predict(snapshot, input, sales)).toMatchObject({
      status: 'estimate',
      jod: 61176,
      lowerJod: 45320,
      upperJod: 82579,
      typicalLowerJod: 55354,
      typicalUpperJod: 67610,
      coveragePercent: 80,
      typicalCoveragePercent: 51,
      maeJod: 2400,
      tested: 30,
      totalTestRows: 40,
      similarCount: 5,
      similarScope: 'matching',
      similarLowerJod: 45000,
      similarUpperJod: 55000,
    });
    expect(predict(snapshot, { ...input, areaSqm: 70 }).jod).toBe(40000);
    expect(predict(snapshot, { ...input, areaSqm: 120 }).jod).toBe(72000);
  });

  it('uses adjacent prices even for flat sections and handles a single supported size', () => {
    const single = structuredClone(snapshot);
    const prices = single.models.sale!.basicSale!.curves['Test|2|new'];
    prices[11] = prices[10];
    expect(predict(single, input).jod).toBe(60000);
    Object.assign(single.models.sale!.segments.Test, {
      minArea: 100,
      maxArea: 100,
    });
    expect(predict(single, input).jod).toBe(40000);
  });

  it('treats nulls as missing and routes every learned detail to the standard model', () => {
    const rich = structuredClone(snapshot);
    const sale = rich.models.sale!;
    sale.extras = {};
    for (const [key, value] of [
      ['floor', 'ground'],
      ['bathrooms', '2'],
      ['facing', 'east'],
      ['furnished', 'no'],
      ['outdoor', 'no'],
    ]) {
      sale.extras[key] = [value];
      sale.weights[key + ':' + value] = Math.log(1.1);
      expect(predict(rich, { ...input, [key]: null }).jod).toBe(61176);
      expect(predict(rich, { ...input, [key]: value })).toMatchObject({
        jod: 55000,
        lowerJod: 45030,
        upperJod: 67178,
        maeJod: 3200,
        coveragePercent: 70,
      });
    }
  });

  it('falls back to the legacy price and evidence for invalid profiles and curves', () => {
    const metrics = basicSale.metrics;
    const invalidCurves = [
      curve.slice(1),
      [...curve, 74000],
      [0, ...curve.slice(1)],
      [...curve.slice(0, 16), 80000.5],
      [...curve.slice(0, 16), 69000],
      [...curve.slice(0, 16), Number.MAX_SAFE_INTEGER + 1],
    ];
    for (const override of [
      { version: 2 },
      { metrics: null },
      { radius: Number.NaN },
      { radius: 709 },
      { typicalRadius: 0 },
      { typicalRadius: 0.3 },
      { metrics: { ...metrics, maeJod: metrics.baselineMaeJod } },
      { metrics: { ...metrics, supported: 29 } },
      { metrics: { ...metrics, testRows: 41 } },
      { metrics: { ...metrics, typicalCoveragePercent: undefined } },
      { metrics: { ...metrics, typicalCoveragePercent: Number.NaN } },
      { metrics: { ...metrics, typicalCoveragePercent: 81 } },
      { curves: null },
      { curves: { 'Test|3|new': curve } },
      ...invalidCurves.map((prices) => ({ curves: { 'Test|2|new': prices } })),
    ]) {
      const sale = {
        ...s.models.sale!,
        basicSale: { ...basicSale, ...override },
      };
      expect(predict({ ...s, models: { sale } }, input)).toEqual(
        predict(s, input),
      );
    }
  });

  it('preserves model, comparable and input eligibility and area rent', () => {
    const weak = structuredClone(snapshot);
    weak.models.sale!.metrics.supported = 19;
    expect(predict(weak, input).status).toBe('insufficient_data');
    const overflow = structuredClone(snapshot);
    overflow.models.sale!.weights.bias = 709;
    expect(predict(overflow, input).status).toBe('insufficient_data');
    expect(predict(snapshot, input, sales.slice(1)).status).toBe(
      'insufficient_data',
    );
    for (const detail of [{ areaSqm: 69 }, { areaSqm: 121 }, { floor: 'roof' }])
      expect(predict(snapshot, { ...input, ...detail }).status).toBe(
        'insufficient_data',
      );
    const reference = { ...input, mode: 'reference' as const, areaSqm: 110 };
    expect(predict(snapshot, reference, sales)).toEqual(
      predict(s, reference, sales),
    );
    expect(availableAreas(snapshot, sales)).toEqual(availableAreas(s, sales));
  });
});

describe('sale estimates with partial details', () => {
  const standard = structuredClone(s);
  const sale = standard.models.sale!;
  sale.extras = {
    floor: ['ground'],
    bathrooms: ['2'],
    furnished: ['no'],
    facing: ['east'],
    outdoor: ['yes'],
  };
  for (const [key, [value]] of Object.entries(sale.extras))
    sale.weights[key + ':' + value] = 0;
  const weights = {
    ...sale.weights,
    'floor:ground': Math.log(1.2),
    outdoorSize: 0,
  };
  const metrics = { ...basicSale.metrics, supported: 24, testRows: 31 };
  const profile = {
    version: 1 as const,
    radius: 0.3,
    typicalRadius: 0.1,
    metrics,
    weights,
  };
  const key = 'floor+furnished+facing+outdoor';
  const details = {
    ...input,
    outdoor: 'yes',
    furnished: 'no',
    facing: 'east',
    floor: 'ground',
  };
  const snapshot = structuredClone(standard);
  snapshot.models.sale!.basicSale = basicSale;
  snapshot.models.sale!.partialSale = {
    [key]: profile,
    floor: {
      ...profile,
      weights: { ...s.models.sale!.weights, 'floor:ground': Math.log(1.3) },
    },
    'floor+bathrooms': profile,
  };

  it('calibrates bathroom forms without substituting another price', () => {
    const rich = structuredClone(snapshot);
    rich.models.sale!.saleRanges = { 'floor+bathrooms': { ...profile } };
    const ask = { ...input, bathrooms: '2', floor: 'ground' };
    expect(predict(rich, ask)).toMatchObject({
      jod: predict(standard, ask).jod,
      maeJod: metrics.maeJod,
      tested: 24,
      totalTestRows: 31,
      typicalCoveragePercent: metrics.typicalCoveragePercent,
    });
    const other = { ...ask, facing: 'east' };
    expect(predict(rich, other)).toEqual(predict(standard, other));
    rich.models.sale!.saleRanges['floor+bathrooms'].radius = 0;
    expect(predict(rich, ask)).toEqual(predict(standard, ask));
  });

  it('uses exactly the supplied fields in model order with their own evidence', () => {
    expect(predict(snapshot, details)).toMatchObject({
      jod: 60000,
      maeJod: 2400,
      tested: 24,
      totalTestRows: 31,
      lowerJod: 44449,
      upperJod: 80992,
      coveragePercent: 80,
      typicalLowerJod: 54290,
      typicalUpperJod: 66311,
      typicalCoveragePercent: 51,
    });
    const floor = { ...input, floor: 'ground' };
    const omitted: Record<string, null> = { facing: null, bathrooms: null };
    expect(predict(snapshot, { ...floor, ...omitted }).jod).toBe(65000);
    for (const extra of [{ bathrooms: '2' }, { outdoor: 'yes' }]) {
      const ask = { ...floor, ...extra };
      expect(predict(snapshot, ask)).toEqual(predict(standard, ask));
    }
    expect(predict(snapshot, { ...floor, floor: 'roof' }).status).toBe(
      'insufficient_data',
    );
    expect(predict(snapshot, details, []).status).toBe('insufficient_data');
    expect(predict(snapshot, input).jod).toBe(61176);
  });

  it('selects each of the 15 nonempty subsets without bathrooms', () => {
    const all = structuredClone(standard);
    const fields = ['floor', 'furnished', 'facing', 'outdoor'] as const;
    const model = all.models.sale!;
    model.partialSale = {};
    for (let mask = 1; mask < 16; mask++) {
      const subset = fields.filter((_, index) => mask & (1 << index));
      const extras = Object.fromEntries(
        subset.map((name) => [name, details[name]]),
      );
      model.partialSale[subset.join('+')] = {
        ...profile,
        weights: { ...weights, 'floor:ground': 0, bias: Math.log(500 + mask) },
      };
      expect(predict(all, { ...input, ...extras }).jod).toBe(
        100 * (500 + mask),
      );
    }
  });

  it('falls back for incomplete coefficients, invalid evidence or unsafe prices', () => {
    for (const override of [
      { version: 0 },
      { weights: null },
      { typicalRadius: -1 },
      { metrics: { ...metrics, supported: 31 } },
      { metrics: { ...metrics, testRows: 41 } },
      { metrics: { ...metrics, supported: 19 } },
      { weights: { ...weights, bias: 709 } },
      ...[
        'bias',
        'area',
        'condition:new',
        'district:Test',
        'rooms:2',
        'floor:ground',
        'facing:east',
        'furnished:no',
        'outdoor:yes',
        'outdoorSize',
      ].map((name) => ({ weights: { ...weights, [name]: undefined } })),
    ]) {
      const partialSale = { [key]: { ...profile, ...override } };
      const candidate = {
        ...standard,
        models: { sale: { ...sale, partialSale } },
      };
      expect(predict(candidate, details)).toEqual(predict(standard, details));
    }
  });
});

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

test('a relabeled sale snapshot cannot become a rental estimate without rental evidence', () => {
  const sale = s.models.sale!;
  const rent = {
    ...sale,
    kind: 'rent' as const,
    weights: { ...sale.weights, 'condition:furnished': 0 },
    segments: { Test: { ...sale.segments.Test, conditions: ['furnished'] } },
  };
  const snapshot = { ...s, models: { rent } };
  expect(
    predict(snapshot, { ...input, mode: 'rent', condition: 'furnished' })
      .status,
  ).toBe('insufficient_data');
  expect(availableAreas(snapshot).map((a) => a.mode)).toEqual(['reference']);
});

test.each([
  { coveragePercent: 101 },
  { maeJod: -1 },
  { supported: 41 },
  { supported: 21.5 },
])('inconsistent evaluation metadata %j cannot support a price', (override) => {
  const broken = structuredClone(s);
  Object.assign(broken.models.sale!.metrics, override);
  expect(predict(broken, input).status).toBe('insufficient_data');
  expect(availableAreas(broken).map((a) => a.mode)).toEqual(['reference']);
});

test('rental evidence must include a strictly later, supported evaluation', () => {
  const sale = s.models.sale!;
  const rent = {
    ...sale,
    kind: 'rent' as const,
    training: 100,
    calibration: 25,
    observationDates: 3,
    metrics: { ...sale.metrics, calibrationUsed: 23 },
    basicSale: { ...basicSale, curves: { 'Test|2|furnished': curve } },
    laterHoldout: {
      ...sale.metrics,
      fromDate: '2026-11-02',
      asOf: '2026-11-05',
    },
    weights: {
      bias: Math.log(4),
      area: 0,
      'district:Test': 0,
      'rooms:2': 0,
      'condition:furnished': 0,
    },
    segments: { Test: { ...sale.segments.Test, conditions: ['furnished'] } },
  };
  const rentalInput = {
    ...input,
    mode: 'rent' as const,
    condition: 'furnished',
  };
  const snapshot = { ...s, models: { rent } };
  expect(predict(snapshot, rentalInput)).toMatchObject({
    status: 'estimate',
    jod: 400,
  });
  const later = {
    ...rent.laterHoldout,
    supported: 21,
    testRows: 27,
    coveragePercent: 76.2,
    maeJod: 42,
  };
  expect(
    predict(
      { ...snapshot, models: { rent: { ...rent, laterHoldout: later } } },
      rentalInput,
    ),
  ).toMatchObject({
    status: 'estimate',
    jod: 400,
    maeJod: 42,
    tested: 21,
    totalTestRows: 27,
    coveragePercent: 76.2,
    asOf: rent.asOf,
  });
  for (const override of [
    { training: 99 },
    { calibration: 9 },
    { observationDates: 2 },
    { metrics: { ...rent.metrics, calibrationUsed: 19 } },
    { laterHoldout: { ...rent.laterHoldout, fromDate: rent.asOf } },
    { laterHoldout: { ...rent.laterHoldout, supported: 19 } },
    { laterHoldout: { ...rent.laterHoldout, maeJod: 6000 } },
  ]) {
    const rejected = { ...s, models: { rent: { ...rent, ...override } } };
    expect(predict(rejected, rentalInput).status).toBe('insufficient_data');
    expect(availableAreas(rejected).map((a) => a.mode)).toEqual(['reference']);
  }
});

test('corrupt snapshot payloads cannot issue a price or trigger an exception', () => {
  for (const malformed of [
    {},
    { models: { sale: { kind: 'sale' } } },
    { models: {}, index: {} },
    { models: { sale: { ...s.models.sale, weights: { bias: '0' } } } },
    {
      models: { sale: { ...s.models.sale, segments: { Test: { count: 8 } } } },
    },
  ]) {
    const snapshot = { revision: 'demo', ...malformed };
    expect(availableAreas(snapshot)).toEqual([]);
    expect(predict(snapshot, input).status).toBe('insufficient_data');
    expect(
      predict(snapshot, {
        mode: 'reference',
        neighborhood: 'Test',
        bedrooms: 2,
      }).status,
    ).toBe('insufficient_data');
  }
});

test('outdoor space changes what each listed metre is worth', () => {
  const garden = structuredClone(s);
  const sale = garden.models.sale!;
  sale.extras = { outdoor: ['no', 'yes'] };
  Object.assign(sale.weights, {
    'outdoor:no': 0,
    'outdoor:yes': 0,
    outdoorSize: -0.5,
  });
  const size = sale.segments.Test.maxArea;
  const big = { ...input, areaSqm: size };
  const plain = predict(garden, { ...big, outdoor: 'no' }).jod!;
  expect(predict(garden, { ...big, outdoor: 'yes' }).jod! / plain).toBeCloseTo(
    Math.exp(-0.5 * Math.log(size / 150)),
    3,
  );
  sale.weights.outdoorSize = Number.NaN;
  expect(predict(garden, big).status).toBe('insufficient_data');
});

test('the likely range needs its own measured coverage', () => {
  const tight = structuredClone(s);
  tight.models.sale!.typicalRadius = 0.1;
  expect(predict(tight, input).typicalLowerJod).toBeUndefined();
  tight.models.sale!.metrics.typicalCoveragePercent = 52;
  expect(predict(tight, input)).toMatchObject({
    typicalLowerJod: 45241,
    typicalUpperJod: 55259,
    typicalCoveragePercent: 52,
  });
});

test('optional sale details move the price only when the model learned them', () => {
  const rich = structuredClone(s);
  const sale = rich.models.sale!;
  sale.extras = { floor: ['ground'] };
  sale.weights['floor:ground'] = Math.log(1.1);
  expect(predict(rich, input).jod).toBe(50000);
  expect(predict(rich, { ...input, floor: 'ground' }).jod).toBe(55000);
  expect(predict(rich, { ...input, floor: 'roof' }).status).toBe(
    'insufficient_data',
  );
  expect(predict(s, { ...input, floor: 'ground' }).status).toBe(
    'insufficient_data',
  );
  expect(availableAreas(rich).find((a) => a.mode === 'sale')?.extras).toEqual({
    floor: ['ground'],
  });
});

test('choices are listed in their natural order', () => {
  const rich = structuredClone(s);
  const sale = rich.models.sale!;
  sale.extras = { floor: ['1', '4+', 'basement', 'ground'] };
  sale.segments.Test.conditions = ['1-5', '10-19', '6-9', 'new'];
  for (const c of ['1-5', '10-19', '6-9']) sale.weights['condition:' + c] = 0;
  for (const f of sale.extras.floor) sale.weights['floor:' + f] = 0;
  expect(availableAreas(rich).find((a) => a.mode === 'sale')).toMatchObject({
    conditions: ['new', '1-5', '6-9', '10-19'],
    extras: { floor: ['basement', 'ground', '1', '4+'] },
  });
});

describe('rent adjusted for details', () => {
  const sales = [80, 90, 100, 110, 120].map((size) => [
    'Test',
    size,
    2,
    'new',
    50000,
    {},
  ]);
  const rent = (more: Partial<MarketInput>, rows: unknown = sales) =>
    predict(
      s,
      { mode: 'reference', neighborhood: 'Test', bedrooms: 2, ...more },
      rows,
    );
  it('keeps the usual home at the area rent and moves with size', () => {
    expect(rent({})).toMatchObject({ jod: 300 });
    expect(rent({}).areaJod).toBeUndefined();
    expect(rent({ areaSqm: 100 })).toMatchObject({ jod: 300, areaJod: 300 });
    expect(rent({ areaSqm: 120 }).jod).toBeGreaterThan(300);
    expect(rent({ areaSqm: 80 }).jod).toBeLessThan(300);
  });
  it('gives no figure outside the listings or without them', () => {
    expect(rent({ areaSqm: 400 }).status).toBe('insufficient_data');
    expect(rent({ areaSqm: 100 }, null).status).toBe('insufficient_data');
    expect(rent({ condition: 'furnished' }).status).toBe('insufficient_data');
  });
  it('offers the details only with listings', () => {
    const area = (rows?: unknown) =>
      availableAreas(s, rows).find((a) => a.mode === 'reference');
    expect(area()?.conditions).toEqual([]);
    expect(area(sales)?.conditions).toEqual(['new']);
  });

  it('keeps a rounded result inside half to double the published rent', () => {
    const adjusted = structuredClone(s);
    adjusted.index!.entries[0].median = 303;
    const request = {
      mode: 'reference',
      neighborhood: 'Test',
      bedrooms: 2,
    } as const;
    const rows = [...sales, ['Test', 200, 2, 'new', 90000, {}]];
    // The median size is now 105. Include a seventh observation for exactly 100.
    rows.push(['Test', 100, 2, 'new', 50000, {}]);
    expect(predict(adjusted, request, rows).jod).toBe(303);
    expect(predict(adjusted, { ...request, areaSqm: 200 }, rows).status).toBe(
      'insufficient_data',
    );
  });

  it('rejects duplicate reference cells instead of choosing the first price', () => {
    const ambiguous = structuredClone(s);
    ambiguous.index!.entries.push({
      ...ambiguous.index!.entries[0],
      median: 750,
    });
    expect(availableAreas(ambiguous).map((a) => a.mode)).toEqual(['sale']);
    expect(
      predict(ambiguous, {
        mode: 'reference',
        neighborhood: 'Test',
        bedrooms: 2,
      }).status,
    ).toBe('insufficient_data');
  });
});
