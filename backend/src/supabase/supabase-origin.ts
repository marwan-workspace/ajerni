import { ConfigService } from '@nestjs/config';

export const LOCAL_SUPABASE_ORIGIN = 'http://127.0.0.1:54321';

export function getSupabaseOrigin(config: ConfigService): string {
  const url = new URL(config.getOrThrow<string>('SUPABASE_URL'));
  const isLocalDevelopment =
    config.get<string>('NODE_ENV') === 'development' &&
    config.get<string>('AJERNI_LOCAL_SUPABASE') === 'true' &&
    url.origin === LOCAL_SUPABASE_ORIGIN;

  if (
    (url.protocol !== 'https:' && !isLocalDevelopment) ||
    url.pathname !== '/' ||
    url.username ||
    url.password ||
    url.search ||
    url.hash ||
    url.hostname === 'your-project-id.supabase.co'
  ) {
    throw new Error('SUPABASE_URL must be an HTTPS project origin');
  }
  return url.origin;
}
