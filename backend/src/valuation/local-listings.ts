import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { LOCAL_SUPABASE_ORIGIN } from '../supabase/supabase-origin';

// Public sale listings for similar-home matching, kept in an ignored local file.
export function localListings(env: NodeJS.ProcessEnv): unknown {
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
    'sales.json',
  );
  if (!existsSync(file)) return;
  try {
    return JSON.parse(readFileSync(file, 'utf8')) as unknown;
  } catch {
    // The model price must remain available without the listings.
    console.warn('Local sales.json unavailable or malformed');
    return;
  }
}
