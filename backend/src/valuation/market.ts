import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  IsIn,
  IsInt,
  IsString,
  Length,
  Max,
  Min,
  ValidateIf,
} from 'class-validator';

export const modes = ['sale', 'rent', 'reference'] as const;
export const ages = ['new', '1-5', '6-9', '10-19', '20+'];
export const furnishings = ['furnished', 'unfurnished'];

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
}

export class MarketArea {
  @ApiProperty() name!: string;
  @ApiProperty({ enum: modes }) mode!: (typeof modes)[number];
  @ApiProperty() asOf!: string;
  @ApiProperty({ type: [Number] }) bedrooms!: number[];
  @ApiProperty({ type: [String] }) conditions!: string[];
  @ApiPropertyOptional() minArea?: number;
  @ApiPropertyOptional() maxArea?: number;
}

export class Estimate {
  @ApiProperty({ enum: ['estimate', 'benchmark', 'insufficient_data'] })
  status!: 'estimate' | 'benchmark' | 'insufficient_data';
  @ApiProperty({ enum: modes }) mode!: (typeof modes)[number];
  @ApiPropertyOptional() asOf?: string;
  @ApiPropertyOptional() revision?: string;
  @ApiPropertyOptional() count?: number;
  @ApiPropertyOptional() jod?: number;
  @ApiPropertyOptional() lowerJod?: number;
  @ApiPropertyOptional() upperJod?: number;
  @ApiPropertyOptional() maeJod?: number;
  @ApiPropertyOptional() tested?: number;
  @ApiPropertyOptional() totalTestRows?: number;
  @ApiPropertyOptional() coveragePercent?: number;
}

interface Model {
  kind: 'sale' | 'rent';
  asOf: string;
  metrics: {
    maeJod: number;
    baselineMaeJod: number;
    supported: number;
    testRows: number;
    coveragePercent: number;
  };
  radius: number;
  weights: Record<string, number>;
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

function eligible(model: Model | undefined, mode: string): model is Model {
  return (
    !!model &&
    model.kind === mode &&
    model.metrics.supported >= 20 &&
    model.metrics.maeJod < model.metrics.baselineMaeJod &&
    model.radius > 0 &&
    Number.isFinite(model.radius)
  );
}
export function availableAreas(s: Snapshot | null): MarketArea[] {
  const list: MarketArea[] = [];
  if (!s) return list;
  for (const mode of ['sale', 'rent'] as const) {
    const m = s.models[mode];
    if (!eligible(m, mode)) continue;
    for (const [name, g] of Object.entries(m.segments)) {
      if (g.count >= 8)
        list.push({
          name,
          mode,
          asOf: m.asOf,
          bedrooms: g.rooms,
          conditions: g.conditions,
          minArea: g.minArea,
          maxArea: g.maxArea,
        });
    }
  }
  const index = s.index;
  if (index) {
    const byName = new Map<string, number[]>();
    for (const item of index.entries) {
      if (item.count < 8 || !(item.median > 0)) continue;
      byName.set(item.area, [...(byName.get(item.area) ?? []), item.bedrooms]);
    }
    for (const [name, bedrooms] of byName)
      list.push({
        name,
        mode: 'reference',
        asOf: index.asOf,
        bedrooms,
        conditions: [],
      });
  }
  return list.sort((a, b) => a.name.localeCompare(b.name));
}

export function predict(s: Snapshot | null, input: MarketInput): Estimate {
  const { neighborhood, bedrooms, areaSqm, mode, condition } = input;
  const empty: Estimate = { status: 'insufficient_data', mode };
  if (!s) return empty;
  const revision = s.revision;
  if (mode === 'reference') {
    if (!s.index || condition !== undefined || areaSqm !== undefined)
      return empty;
    const row = s.index.entries.find(
      (x) => x.area === neighborhood && x.bedrooms === bedrooms,
    );
    if (!row || row.count < 8 || !(row.median > 0)) return empty;
    return {
      status: 'benchmark',
      mode,
      revision,
      asOf: s.index.asOf,
      count: row.count,
      jod: row.median,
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
    g.count < 8 ||
    !g.rooms.includes(bedrooms) ||
    !condition ||
    !g.conditions.includes(condition) ||
    !(mode === 'rent' ? furnishings : ages).includes(condition)
  )
    return empty;
  const w = m.weights;
  const price =
    areaSqm *
    Math.exp(
      w.bias +
        w.area * Math.log(areaSqm / 150) +
        w['district:' + neighborhood] +
        w['rooms:' + bedrooms] +
        w['condition:' + condition],
    );
  const factor = Math.exp(m.radius);
  if (!Number.isFinite(price * factor) || price < 1) return empty;
  const { maeJod, supported, testRows, coveragePercent } = m.metrics;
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
  };
}
