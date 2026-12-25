import { similarHomes } from './similar-homes';
import type { MarketInput } from './property-valuation';

const home = (area: string, sqm: number, price: number, floor = '1') => [
  area,
  sqm,
  3,
  '1-5',
  price,
  { floor },
];
const input = {
  mode: 'sale',
  neighborhood: 'Khalda',
  bedrooms: 3,
  areaSqm: 200,
  condition: '1-5',
  floor: '1',
} as MarketInput;
const estimate = () => 100000;

describe('similarHomes', () => {
  it('reports the lowest and highest matching homes', () => {
    const rows = [90, 95, 100, 105, 130].map((k) =>
      home('Khalda', 200, k * 1000),
    );
    expect(similarHomes(rows, input, 100000, estimate)).toEqual({
      jod: 100000,
      similarCount: 5,
      similarLowerJod: 90000,
      similarUpperJod: 130000,
      similarScope: 'matching',
    });
  });

  it('widens the details before leaving the area', () => {
    const rows = [1, 2, 3, 4, 5].map(() => home('Khalda', 200, 100000, '3'));
    expect(similarHomes(rows, input, 100000, estimate)).toMatchObject({
      similarScope: 'close',
      similarCount: 5,
    });
  });

  it('borrows from similarly priced areas when the area has too few', () => {
    const rows = [
      home('Khalda', 200, 100000),
      ...Array.from({ length: 8 }, () => home('Sweifieh', 200, 102000)),
    ];
    expect(similarHomes(rows, input, 100000, estimate)).toMatchObject({
      similarScope: 'similar_areas',
      similarCount: 9,
    });
  });

  it('stays out of the way without usable listings', () => {
    expect(similarHomes(undefined, input, 1, estimate)).toBeUndefined();
    expect(similarHomes([['bad']], input, 1, estimate)).toBeUndefined();
  });
});
