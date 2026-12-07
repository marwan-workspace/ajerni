import { ConfigService } from '@nestjs/config';
import { getSupabaseOrigin, LOCAL_SUPABASE_ORIGIN } from './supabase-origin';

describe('getSupabaseOrigin', () => {
  it('keeps deployed projects on HTTPS', () => {
    const config = new ConfigService({
      NODE_ENV: 'production',
      SUPABASE_URL: 'https://example.supabase.co/',
    });
    expect(getSupabaseOrigin(config)).toBe('https://example.supabase.co');
  });

  it('accepts the explicit local development origin', () => {
    const config = new ConfigService({
      NODE_ENV: 'development',
      AJERNI_LOCAL_SUPABASE: 'true',
      SUPABASE_URL: LOCAL_SUPABASE_ORIGIN,
    });
    expect(getSupabaseOrigin(config)).toBe(LOCAL_SUPABASE_ORIGIN);
  });

  it.each([
    ['production', 'true', LOCAL_SUPABASE_ORIGIN],
    ['test', 'true', LOCAL_SUPABASE_ORIGIN],
    ['development', 'false', LOCAL_SUPABASE_ORIGIN],
    ['development', 'true', 'http://example.com:54321'],
    ['development', 'true', 'http://127.0.0.1:54322'],
    ['development', 'true', `${LOCAL_SUPABASE_ORIGIN}/auth/v1`],
    ['development', 'true', `${LOCAL_SUPABASE_ORIGIN}?source=test`],
    ['development', 'true', 'http://user:pass@127.0.0.1:54321'],
  ])(
    'rejects an invalid origin in %s with local mode %s',
    (env, local, url) => {
      const config = new ConfigService({
        NODE_ENV: env,
        AJERNI_LOCAL_SUPABASE: local,
        SUPABASE_URL: url,
      });
      expect(() => getSupabaseOrigin(config)).toThrow('HTTPS project origin');
    },
  );
});
