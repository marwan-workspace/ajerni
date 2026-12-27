import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  IsIn,
  IsInt,
  IsOptional,
  IsString,
  Length,
  Max,
  Min,
  ValidateIf,
} from 'class-validator';
import { isHome, median, similarHomes } from './similar-homes';

export const modes = ['sale', 'rent', 'reference'] as const;
export const ages = ['new', '1-5', '6-9', '10-19', '20+'];
export const furnishings = ['furnished', 'unfurnished'];
// Optional sale details. A model offers only the values it learned.
export const extraValues = {
  floor: ['basement', 'semi-ground', 'ground', '1', '2', '3', '4+', 'roof'],
  bathrooms: ['1', '2', '3', '4', '5'],
  furnished: ['yes', 'semi', 'no'],
  facing: [
    'north',
    'south',
    'east',
    'west',
    'northeast',
    'northwest',
    'southeast',
    'southwest',
  ],
  outdoor: ['yes', 'no'],
};
export const extraKeys = Object.keys(
  extraValues,
) as (keyof typeof extraValues)[];

export class MarketInput {
  @ApiProperty({ enum: modes })
  @IsIn(modes)
  mode!: (typeof modes)[number];
  @ApiProperty({ example: 'Sweifieh' })
  @IsString()
  @Length(1, 60)
  neighborhood!: string;
  @ApiProperty() @IsInt() @Min(1) @Max(5) bedrooms!: number;
  @ApiPropertyOptional()
  @ValidateIf(
    (x: MarketInput) => x.mode !== 'reference' || x.areaSqm !== undefined,
  )
  @IsInt()
  @Min(40)
  @Max(500)
  areaSqm?: number;
  @ApiPropertyOptional({ enum: [...ages, ...furnishings] })
  @ValidateIf(
    (x: MarketInput) => x.mode !== 'reference' || x.condition !== undefined,
  )
  @IsIn([...ages, ...furnishings])
  condition?: string;
  @ApiPropertyOptional({ enum: extraValues.floor })
  @IsOptional()
  @IsIn(extraValues.floor)
  floor?: string;
  @ApiPropertyOptional({ enum: extraValues.bathrooms })
  @IsOptional()
  @IsIn(extraValues.bathrooms)
  bathrooms?: string;
  @ApiPropertyOptional({ enum: extraValues.furnished })
  @IsOptional()
  @IsIn(extraValues.furnished)
  furnished?: string;
  @ApiPropertyOptional({ enum: extraValues.facing })
  @IsOptional()
  @IsIn(extraValues.facing)
  facing?: string;
  @ApiPropertyOptional({ enum: extraValues.outdoor })
  @IsOptional()
  @IsIn(extraValues.outdoor)
  outdoor?: string;
}

export class MarketArea {
  @ApiProperty() name!: string;
  @ApiProperty({ enum: modes }) mode!: (typeof modes)[number];
  @ApiProperty() asOf!: string;
  @ApiProperty({ type: [Number] }) bedrooms!: number[];
  @ApiProperty({ type: [String] }) conditions!: string[];
  @ApiPropertyOptional() minArea?: number;
  @ApiPropertyOptional() maxArea?: number;
  @ApiPropertyOptional({
    type: 'object',
    additionalProperties: { type: 'array', items: { type: 'string' } },
  })
  extras?: Record<string, string[]>;
}

export class Estimate {
  @ApiProperty({ enum: ['estimate', 'benchmark', 'insufficient_data'] })
  status!: 'estimate' | 'benchmark' | 'insufficient_data';
  @ApiProperty({ enum: modes }) mode!: (typeof modes)[number];
  @ApiPropertyOptional() asOf?: string;
  @ApiPropertyOptional() revision?: string;
  @ApiPropertyOptional() count?: number;
  @ApiPropertyOptional() similarCount?: number;
  @ApiPropertyOptional() similarLowerJod?: number;
  @ApiPropertyOptional() similarUpperJod?: number;
  @ApiPropertyOptional({ enum: ['matching', 'close', 'similar_areas'] })
  similarScope?: 'matching' | 'close' | 'similar_areas';
  @ApiPropertyOptional() jod?: number;
  @ApiPropertyOptional({
    description: 'Published area rent behind a rent adjusted for details',
  })
  areaJod?: number;
  @ApiPropertyOptional() lowerJod?: number;
  @ApiPropertyOptional() upperJod?: number;
  @ApiPropertyOptional() typicalLowerJod?: number;
  @ApiPropertyOptional() typicalUpperJod?: number;
  @ApiPropertyOptional() typicalCoveragePercent?: number;
  @ApiPropertyOptional() maeJod?: number;
  @ApiPropertyOptional() tested?: number;
  @ApiPropertyOptional() totalTestRows?: number;
  @ApiPropertyOptional() coveragePercent?: number;
}

interface Evaluation {
  maeJod: number;
  baselineMaeJod: number;
  supported: number;
  testRows: number;
  coveragePercent: number;
  typicalCoveragePercent?: number;
}
interface PriceRange {
  metrics: Evaluation;
  radius: number;
  typicalRadius?: number;
}
interface SaleProfile extends PriceRange {
  version: 1;
  typicalRadius: number;
}
interface BasicSale extends SaleProfile {
  curves: Record<string, number[]>;
}
interface PartialSale extends SaleProfile {
  weights: Record<string, number>;
}
interface Model extends PriceRange {
  kind: 'sale' | 'rent';
  asOf: string;
  laterHoldout?: Evaluation;
  basicSale?: BasicSale;
  partialSale?: Record<string, PartialSale>;
  saleRanges?: Record<string, SaleProfile>;
  weights: Record<string, number>;
  extras?: Record<string, string[]>;
  segments: Record<
    string,
    {
      count: number;
      minArea: number;
      maxArea: number;
      rooms: number[];
      conditions: string[];
    }
  >;
}
export interface Snapshot {
  revision: string;
  models: Partial<Record<'sale' | 'rent', Model>>;
  index?: {
    asOf: string;
    entries: {
      area: string;
      bedrooms: number;
      median: number;
      count: number;
    }[];
  };
}

function record(value: unknown): value is Record<string, unknown> {
  return !!value && typeof value === 'object' && !Array.isArray(value);
}
function count(value: unknown, min: number): value is number {
  return (
    typeof value === 'number' && Number.isSafeInteger(value) && value >= min
  );
}
function day(value: unknown): value is string {
  return (
    typeof value === 'string' &&
    /^\d{4}-\d{2}-\d{2}$/.test(value) &&
    Number.isFinite(Date.parse(value)) &&
    new Date(value).toISOString().startsWith(value)
  );
}
function evaluated(value: unknown): value is Evaluation {
  return (
    record(value) &&
    count(value.supported, 20) &&
    count(value.testRows, value.supported) &&
    typeof value.maeJod === 'number' &&
    value.maeJod >= 0 &&
    typeof value.baselineMaeJod === 'number' &&
    Number.isFinite(value.baselineMaeJod) &&
    value.maeJod < value.baselineMaeJod &&
    typeof value.coveragePercent === 'number' &&
    value.coveragePercent >= 0 &&
    value.coveragePercent <= 100
  );
}
function eligible(model: unknown, mode: string): model is Model {
  if (
    !record(model) ||
    model.kind !== mode ||
    !day(model.asOf) ||
    !record(model.metrics) ||
    !evaluated(model.metrics) ||
    typeof model.radius !== 'number' ||
    model.radius <= 0 ||
    !Number.isFinite(Math.exp(model.radius)) ||
    !record(model.weights) ||
    !record(model.segments)
  )
    return false;
  if (mode === 'rent') {
    const later = model.laterHoldout;
    if (
      !count(model.training, 100) ||
      !count(model.calibration, 20) ||
      !count(model.observationDates, 3) ||
      !count(model.metrics.calibrationUsed, 20) ||
      model.calibration < model.metrics.calibrationUsed ||
      model.training + model.calibration + model.metrics.testRows < 150 ||
      !record(later) ||
      !evaluated(later) ||
      !day(later.fromDate) ||
      !day(later.asOf) ||
      later.fromDate <= model.asOf ||
      later.fromDate > later.asOf
    )
      return false;
  }
  const w = model.weights;
  const conditions = mode === 'rent' ? furnishings : ages;
  if (!Number.isFinite(w.bias) || !Number.isFinite(w.area)) return false;
  if (w.outdoorSize !== undefined && !Number.isFinite(w.outdoorSize))
    return false;
  const extras: unknown = model.extras;
  if (
    extras !== undefined &&
    (mode !== 'sale' ||
      !record(extras) ||
      !Object.entries(extras).every(
        ([key, values]) =>
          extraKeys.includes(key as (typeof extraKeys)[number]) &&
          Array.isArray(values) &&
          values.every(
            (v: unknown) =>
              typeof v === 'string' && Number.isFinite(w[key + ':' + v]),
          ),
      ))
  )
    return false;
  return Object.entries(model.segments).every(
    ([name, g]) =>
      record(g) &&
      count(g.count, 8) &&
      count(g.minArea, 40) &&
      count(g.maxArea, g.minArea) &&
      g.maxArea <= 500 &&
      Number.isFinite(w['district:' + name]) &&
      Array.isArray(g.rooms) &&
      g.rooms.length > 0 &&
      g.rooms.every(
        (n: unknown) =>
          count(n, 1) && n <= 5 && Number.isFinite(w['rooms:' + n]),
      ) &&
      Array.isArray(g.conditions) &&
      g.conditions.length > 0 &&
      g.conditions.every(
        (c: unknown) =>
          typeof c === 'string' &&
          conditions.includes(c) &&
          Number.isFinite(w['condition:' + c]),
      ),
  );
}
function snapshot(
  s: unknown,
): s is { revision: string; models: Record<string, unknown>; index?: unknown } {
  return record(s) && typeof s.revision === 'string' && record(s.models);
}
function referenceIndex(
  index: unknown,
): index is NonNullable<Snapshot['index']> {
  const seen = new Set<string>();
  return (
    record(index) &&
    day(index.asOf) &&
    Array.isArray(index.entries) &&
    index.entries.every((e: unknown) => {
      if (
        !record(e) ||
        typeof e.area !== 'string' ||
        !e.area.trim() ||
        !count(e.bedrooms, 1) ||
        e.bedrooms > 5 ||
        !count(e.count, 0) ||
        typeof e.median !== 'number' ||
        !Number.isFinite(e.median)
      )
        return false;
      const key = e.area.trim().toLowerCase() + ':' + e.bedrooms;
      if (seen.has(key)) return false;
      seen.add(key);
      return true;
    })
  );
}
// The model stores its values alphabetically. People expect 1-5, 6-9, 10-19.
function inNaturalOrder(
  extras: Record<string, string[]>,
): Record<string, string[]> {
  return Object.fromEntries(
    extraKeys
      .filter((key) => extras[key])
      .map((key) => [
        key,
        extraValues[key].filter((v) => extras[key].includes(v)),
      ]),
  );
}
export function availableAreas(s: unknown, sales?: unknown): MarketArea[] {
  const list: MarketArea[] = [];
  if (!snapshot(s)) return list;
  for (const mode of ['sale', 'rent'] as const) {
    const m = s.models[mode];
    if (!eligible(m, mode)) continue;
    // eligible() has already checked every segment's minimum count.
    for (const [name, g] of Object.entries(m.segments)) {
      list.push({
        name,
        mode,
        asOf: m.asOf,
        bedrooms: g.rooms,
        conditions: [...ages, ...furnishings].filter((c) =>
          g.conditions.includes(c),
        ),
        minArea: g.minArea,
        maxArea: g.maxArea,
        ...(m.extras ? { extras: inNaturalOrder(m.extras) } : {}),
      });
    }
  }
  const index = s.index;
  if (referenceIndex(index)) {
    const byName = new Map<string, number[]>();
    for (const item of index.entries) {
      if (item.count < 8 || !(item.median > 0)) continue;
      byName.set(item.area, [...(byName.get(item.area) ?? []), item.bedrooms]);
    }
    // Rent details are weighed with the sale model, so both must be present.
    const m = s.models.sale;
    const details =
      Array.isArray(sales) && eligible(m, 'sale')
        ? {
            conditions: ages.filter((c) =>
              Number.isFinite(m.weights['condition:' + c]),
            ),
            minArea: 40,
            maxArea: 500,
            extras: inNaturalOrder(m.extras ?? {}),
          }
        : { conditions: [] };
    for (const [name, bedrooms] of byName)
      list.push({
        name,
        mode: 'reference',
        asOf: index.asOf,
        bedrooms,
        ...details,
      });
  }
  return list.sort((a, b) => a.name.localeCompare(b.name));
}

// Only for snapshots that measured the tighter range on their test ads.
function likelyRange(m: PriceRange, price: number) {
  const radius = m.typicalRadius;
  const percent = m.metrics.typicalCoveragePercent;
  if (
    typeof radius !== 'number' ||
    !(radius > 0 && radius < m.radius) ||
    typeof percent !== 'number' ||
    !(percent >= 0 && percent <= 100)
  )
    return {};
  return {
    typicalLowerJod: Math.floor(price / Math.exp(radius)),
    typicalUpperJod: Math.ceil(price * Math.exp(radius)),
    typicalCoveragePercent: percent,
  };
}

type Details = Pick<
  MarketInput,
  'areaSqm' | 'condition' | (typeof extraKeys)[number]
>;

// How size, age and details move a price. Area and bedrooms are left out.
function detailFactor(w: Record<string, number>, home: Details): number {
  const size = home.areaSqm!;
  let detail = w['condition:' + home.condition] ?? 0;
  for (const key of extraKeys) {
    const value = home[key];
    if (value) detail += w[key + ':' + value] ?? 0;
  }
  // A listed size that includes a terrace or garden is worth less per extra metre.
  if (home.outdoor === 'yes')
    detail += (w.outdoorSize ?? 0) * Math.log(size / 150);
  return size * Math.exp(w.area * Math.log(size / 150) + detail);
}

function knownExtras(m: Model, input: MarketInput): boolean {
  return extraKeys.every((key) => {
    const value = input[key];
    return value == null || !!m.extras?.[key]?.includes(value);
  });
}

function weightedPrice(w: Record<string, number>, input: MarketInput) {
  return (
    detailFactor(w, input) *
    Math.exp(
      w.bias +
        w['district:' + input.neighborhood] +
        w['rooms:' + input.bedrooms],
    )
  );
}

// Optional profiles have separate calibration. Partial details can restrict
// evaluation to the ads where all supplied fields were observed.
function validSaleProfile(
  profile: unknown,
  parent: Evaluation,
): profile is SaleProfile {
  if (
    !record(profile) ||
    profile.version !== 1 ||
    !evaluated(profile.metrics) ||
    profile.metrics.supported > parent.supported ||
    profile.metrics.testRows > parent.testRows ||
    typeof profile.radius !== 'number' ||
    !Number.isFinite(profile.radius) ||
    typeof profile.typicalRadius !== 'number' ||
    !(profile.typicalRadius > 0 && profile.typicalRadius < profile.radius)
  )
    return false;
  const typical = profile.metrics.typicalCoveragePercent;
  return (
    typeof typical === 'number' &&
    typical >= 0 &&
    typical <= profile.metrics.coveragePercent
  );
}

function curvePrice(curves: BasicSale['curves'], m: Model, input: MarketInput) {
  const { neighborhood, bedrooms, condition, areaSqm } = input;
  const key = `${neighborhood}|${bedrooms}|${condition}`;
  const curve = curves[key];
  if (!Array.isArray(curve) || curve.length !== 17) return;
  let previous = 1;
  for (const point of curve) {
    if (!count(point, previous)) return;
    previous = point;
  }

  // The knots are spaced uniformly in log area. Prices are in whole JOD.
  const { minArea, maxArea } = m.segments[neighborhood];
  const position =
    minArea === maxArea
      ? 0
      : (Math.log(areaSqm! / minArea) / Math.log(maxArea / minArea)) * 16;
  const x = Math.max(0, Math.min(16, position));
  const i = Math.floor(x);
  return curve[i] + (curve[Math.ceil(x)] - curve[i]) * (x - i);
}

// Never drop a supplied field to match a different profile. An absent or
// invalid match leaves the standard price and all its evidence intact.
function saleEstimate(m: Model, input: MarketInput, standardPrice: number) {
  if (input.mode !== 'sale') return;
  const keys = extraKeys.filter((key) => input[key] != null);
  let profile: SaleProfile;
  let price: number | undefined;
  if (!keys.length) {
    const basic = m.basicSale;
    if (
      !validSaleProfile(basic, m.metrics) ||
      basic.metrics.supported !== m.metrics.supported ||
      basic.metrics.testRows !== m.metrics.testRows ||
      !record(basic.curves)
    )
      return;
    profile = basic;
    price = curvePrice(basic.curves, m, input);
  } else if (input.bathrooms != null) {
    if (!record(m.saleRanges)) return;
    const range = m.saleRanges[keys.join('+')];
    if (!validSaleProfile(range, m.metrics)) return;
    profile = range;
    price = standardPrice;
  } else {
    if (!record(m.partialSale)) return;
    const partial = m.partialSale[keys.join('+')];
    if (!validSaleProfile(partial, m.metrics) || !record(partial.weights))
      return;
    const w = partial.weights;
    const required = [
      'bias',
      'area',
      'district:' + input.neighborhood,
      'rooms:' + input.bedrooms,
      'condition:' + input.condition,
      ...keys.map((key) => key + ':' + input[key]),
    ];
    if (input.outdoor === 'yes') required.push('outdoorSize');
    if (!required.every((key) => Number.isFinite(w[key]))) return;
    profile = partial;
    price = weightedPrice(w, input);
  }
  if (
    price === undefined ||
    price < 1 ||
    !Number.isFinite(price * Math.exp(profile.radius))
  )
    return;
  return { price, profile };
}

// shortcut: assumes details move rent as they move sale prices; replace with
// a rent model once permitted rents for individual homes exist.
function rentForDetails(
  m: unknown,
  sales: unknown,
  input: MarketInput,
  areaRent: number,
): number | undefined {
  if (!eligible(m, 'sale') || !Array.isArray(sales)) return;
  const { areaSqm, condition, neighborhood, bedrooms } = input;
  const w = m.weights;
  if (!knownExtras(m, input)) return;
  if (condition && !Number.isFinite(w['condition:' + condition])) return;
  const sameSize = (sales as unknown[])
    .filter(isHome)
    .filter((h) => h[2] === bedrooms);
  const local = sameSize.filter((h) => h[0] === neighborhood);
  const homes = local.length >= 5 ? local : sameSize;
  if (homes.length < 5) return;
  const sizes = homes.map((h) => h[1]);
  if (areaSqm && (areaSqm < Math.min(...sizes) || areaSqm > Math.max(...sizes)))
    return;
  const asked: Details = {
    ...(areaSqm ? { areaSqm } : {}),
    ...(condition ? { condition } : {}),
  };
  for (const key of extraKeys) if (input[key]) asked[key] = input[key];
  // The usual home here, against the same homes with the asked details.
  const usual = homes.map((h) => ({ areaSqm: h[1], condition: h[3], ...h[5] }));
  const ratio =
    median(usual.map((h) => detailFactor(w, { ...h, ...asked }))) /
    median(usual.map((h) => detailFactor(w, h)));
  // Past half or double the area rent the home is too unusual to guess.
  if (!(ratio >= 0.5 && ratio <= 2)) return;
  const rounded = Math.round((areaRent * ratio) / 10) * 10;
  return rounded >= areaRent / 2 && rounded <= areaRent * 2
    ? rounded
    : undefined;
}

export function predict(
  s: unknown,
  input: MarketInput,
  sales?: unknown,
): Estimate {
  const { neighborhood, bedrooms, areaSqm, mode, condition } = input;
  const empty: Estimate = { status: 'insufficient_data', mode };
  if (!snapshot(s)) return empty;
  const revision = s.revision;
  if (mode === 'reference') {
    if (!referenceIndex(s.index)) return empty;
    // No figure for these bedrooms means no answer, not the nearest size.
    const row = s.index.entries.find(
      (x) =>
        x.area === neighborhood &&
        x.bedrooms === bedrooms &&
        x.count >= 8 &&
        x.median > 0,
    );
    if (!row) return empty;
    const detailed =
      areaSqm !== undefined ||
      condition !== undefined ||
      extraKeys.some((key) => input[key] != null);
    const jod = detailed
      ? rentForDetails(s.models.sale, sales, input, row.median)
      : row.median;
    if (jod === undefined) return empty;
    return {
      status: 'benchmark',
      mode,
      revision,
      asOf: s.index.asOf,
      count: row.count,
      jod,
      ...(detailed ? { areaJod: row.median } : {}),
    };
  }
  const m = s.models[mode];
  if (!eligible(m, mode) || !Object.hasOwn(m.segments, neighborhood))
    return empty;
  const g = m.segments[neighborhood];
  if (
    !areaSqm ||
    areaSqm < g.minArea ||
    areaSqm > g.maxArea ||
    !g.rooms.includes(bedrooms) ||
    !condition ||
    !g.conditions.includes(condition) ||
    !(mode === 'rent' ? furnishings : ages).includes(condition)
  )
    return empty;
  if (!knownExtras(m, input)) return empty;
  const standardPrice = weightedPrice(m.weights, input);
  // With listings at hand, a home unlike any of them gets no price.
  const similar = mode === 'sale' ? similarHomes(sales, input) : undefined;
  if (mode === 'sale' && Array.isArray(sales) && !similar) return empty;
  if (!Number.isFinite(standardPrice * Math.exp(m.radius)) || standardPrice < 1)
    return empty;
  const { price, profile } = saleEstimate(m, input, standardPrice) ?? {
    price: standardPrice,
    profile: m,
  };
  const factor = Math.exp(profile.radius);
  // Rent has a mandatory later, disjoint evaluation. Keep asOf tied
  // to the development snapshot, which supplied the actual coefficients.
  const evidence = mode === 'rent' ? m.laterHoldout : profile.metrics;
  if (!evidence) return empty;
  const { maeJod, supported, testRows, coveragePercent } = evidence;
  const likely = likelyRange(profile, price);
  return {
    status: 'estimate',
    mode,
    revision,
    asOf: m.asOf,
    count: g.count,
    jod: Math.round(price),
    lowerJod: Math.floor(price / factor),
    upperJod: Math.ceil(price * factor),
    maeJod,
    tested: supported,
    totalTestRows: testRows,
    coveragePercent,
    ...likely,
    ...similar,
  };
}
