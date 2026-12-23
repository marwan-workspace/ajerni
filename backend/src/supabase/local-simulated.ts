import { NotFoundException } from '@nestjs/common';
import type { ConfigService } from '@nestjs/config';
import { getSupabaseOrigin, LOCAL_SUPABASE_ORIGIN } from './supabase-origin';

const flags = {
  identity: 'AJERNI_LOCAL_DEMO_IDENTITY',
  ownership: 'AJERNI_LOCAL_DEMO_OWNERSHIP',
  signing: 'AJERNI_LOCAL_DEMO_SIGNING',
} as const;

// The synthetic handbook has no additional opt-in. Every privileged
// simulation also needs its own switch before any privileged client is used.
export function requireLocalSimulation(
  config: ConfigService,
  feature: keyof typeof flags | 'handbook',
): void {
  if (
    config.get('NODE_ENV') !== 'development' ||
    config.get('AJERNI_LOCAL_SUPABASE') !== 'true' ||
    (feature !== 'handbook' && config.get(flags[feature]) !== 'true') ||
    getSupabaseOrigin(config) !== LOCAL_SUPABASE_ORIGIN
  ) {
    throw new NotFoundException('Local simulation is unavailable');
  }
}
