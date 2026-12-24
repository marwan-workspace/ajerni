import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { LOCAL_SUPABASE_ORIGIN } from '../supabase/supabase-origin';
import type { ComparableRent, MarketInput } from './property-valuation';

// Only the local developer stack may load this optional research artifact.
export function localComparables(env: NodeJS.ProcessEnv): unknown {
  if (
    env.NODE_ENV !== 'development' ||
    env.AJERNI_LOCAL_SUPABASE !== 'true' ||
    env.SUPABASE_URL !== LOCAL_SUPABASE_ORIGIN
  )
    return;
  const file = join(
    process.cwd(),
    '..',
    '.ajerni-local-supabase',
    'comparables.json',
  );
  if (!existsSync(file)) return;
  try {
    return JSON.parse(readFileSync(file, 'utf8')) as unknown;
  } catch {
    // The primary benchmark must remain available without the supplement.
    console.warn('Local rent comparison file unavailable or malformed');
    return;
  }
}

function amount(value: unknown): value is number {
  return (
    typeof value === 'number' &&
    Number.isSafeInteger(value) &&
    value >= 40000 &&
    value <= 10000000
  );
}

export function rangesFor(data: unknown, input: MarketInput): ComparableRent[] {
  if (input.mode !== 'reference' || !Array.isArray(data)) return [];
  const result = new Map<string, ComparableRent>();
  for (const entry of data as unknown[]) {
    if (!entry || typeof entry !== 'object') continue;
    const row = entry as Record<string, unknown>;
    if (row.area !== input.neighborhood || row.bedrooms !== input.bedrooms)
      continue;
    const { asOf, billing, count, low, mid, high } = row;
    if (
      typeof asOf !== 'string' ||
      !/^\d{4}-\d{2}-\d{2}$/.test(asOf) ||
      !Number.isFinite(Date.parse(asOf)) ||
      new Date(asOf).toISOString().slice(0, 10) !== asOf ||
      asOf > new Date().toISOString().slice(0, 10) ||
      (billing !== 'monthly' && billing !== 'yearly') ||
      typeof count !== 'number' ||
      !Number.isSafeInteger(count) ||
      count < 8 ||
      !amount(low) ||
      !amount(mid) ||
      !amount(high) ||
      low > mid ||
      mid > high
    )
      return [];
    const previous = result.get(billing);
    if (previous?.asOf === asOf) return [];
    if (!previous || previous.asOf < asOf) {
      result.set(billing, {
        asOf,
        billing,
        count,
        lowerJod: low / 1000,
        medianJod: mid / 1000,
        upperJod: high / 1000,
      });
    }
  }
  return [...result.values()];
}
