// Sales comparison over the public listings: what homes like this one were
// advertised for. Listing rows stay in an ignored local file.
import type { MarketInput } from './property-valuation';

type Extras = Record<string, string>;
type Home = [string, number, number, string, number, Extras];
export interface Similar {
  jod: number;
  similarCount: number;
  similarLowerJod: number;
  similarUpperJod: number;
  similarScope: 'matching' | 'close' | 'similar_areas';
}

const ages = ['new', '1-5', '6-9', '10-19', '20+'];
// Dropped in this order until enough homes match.
const details = ['facing', 'outdoor', 'floor', 'bathrooms', 'furnished'];
const enough = 5;
// [details kept, age bands apart, size difference, bedroom difference]
const steps: [string[], number, number, number][] = [
  ...[0, 1, 2, 3, 4, 5].map((i): [string[], number, number, number] => [
    details.slice(i),
    0,
    0.1,
    0,
  ]),
  [[], 1, 0.15, 0],
  [[], 4, 0.2, 0],
  [[], 4, 0.3, 1],
];

function isHome(row: unknown): row is Home {
  return (
    Array.isArray(row) &&
    typeof row[0] === 'string' &&
    typeof row[1] === 'number' &&
    row[1] > 0 &&
    typeof row[2] === 'number' &&
    typeof row[3] === 'string' &&
    typeof row[4] === 'number' &&
    row[4] > 0 &&
    !!row[5] &&
    typeof row[5] === 'object'
  );
}

function median(values: number[]): number {
  const v = [...values].sort((a, b) => a - b);
  const mid = v.length >> 1;
  return v.length % 2 ? v[mid] : (v[mid - 1] + v[mid]) / 2;
}

export function similarHomes(
  data: unknown,
  input: MarketInput,
  target: number,
  estimate: (
    name: string,
    area: number,
    bedrooms: number,
    age: string,
    extras: Extras,
  ) => number | undefined,
): Similar | undefined {
  if (!Array.isArray(data)) return;
  const homes = (data as unknown[]).filter(isHome);
  const asked = input as unknown as Record<string, string | undefined>;
  const fits =
    ([keys, age, size, beds]: (typeof steps)[number]) =>
    (h: Home) =>
      Math.abs(h[2] - input.bedrooms) <= beds &&
      Math.abs(h[1] - input.areaSqm!) <= size * input.areaSqm! &&
      Math.abs(ages.indexOf(h[3]) - ages.indexOf(input.condition!)) <= age &&
      keys.every((k) => asked[k] === undefined || h[5][k] === asked[k]);

  const local = homes.filter((h) => h[0] === input.neighborhood);
  if (!local.length) return;
  let found: Home[] = [];
  let scope: Similar['similarScope'] = 'close';
  for (const [i, step] of steps.entries()) {
    found = local.filter(fits(step));
    if (found.length >= enough) {
      if (i === 0) scope = 'matching';
      break;
    }
  }
  if (found.length < enough) {
    // The five areas with the closest typical price per square metre.
    const perMetre = new Map<string, number[]>();
    for (const h of homes)
      perMetre.set(h[0], [...(perMetre.get(h[0]) ?? []), h[4] / h[1]]);
    const own = median(perMetre.get(input.neighborhood)!);
    const near = [...perMetre]
      .filter(([name, v]) => name === input.neighborhood || v.length >= 8)
      .map(([name, v]) => [name, Math.abs(median(v) - own)] as const)
      .sort((a, b) => a[1] - b[1])
      .slice(0, 6)
      .map(([name]) => name);
    for (const step of steps.slice(5)) {
      found = homes.filter((h) => near.includes(h[0])).filter(fits(step));
      if (found.length >= enough) break;
    }
    scope = 'similar_areas';
    if (found.length < enough) return;
  }
  // Each home's price is moved to the asked size and details with the model.
  const adjusted = found.flatMap((h) => {
    const own = estimate(h[0], h[1], h[2], h[3], h[5]);
    return own ? [(h[4] * target) / own] : [];
  });
  if (!adjusted.length) return;
  return {
    // Half similar homes, half model: the best mix on the training ads.
    jod: Math.round((median(adjusted) + target) / 2),
    similarCount: found.length,
    similarLowerJod: Math.min(...found.map((h) => h[4])),
    similarUpperJod: Math.max(...found.map((h) => h[4])),
    similarScope: scope,
  };
}
