import { NotFoundException } from '@nestjs/common';
import type { ConfigService } from '@nestjs/config';
import {
  getSupabaseOrigin,
  LOCAL_SUPABASE_ORIGIN,
} from '../supabase/supabase-origin';

export function requireLocalAgreementDemo(config: ConfigService) {
  if (
    config.get('NODE_ENV') !== 'development' ||
    config.get('AJERNI_LOCAL_SUPABASE') !== 'true' ||
    config.get('AJERNI_LOCAL_DEMO_SIGNING') !== 'true' ||
    getSupabaseOrigin(config) !== LOCAL_SUPABASE_ORIGIN
  ) {
    throw new NotFoundException('Agreement demo is unavailable');
  }
}
