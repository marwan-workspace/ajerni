import { createRequire } from 'node:module';
import { ConfigService } from '@nestjs/config';
import { createClient } from '@supabase/supabase-js';

const require = createRequire(import.meta.url);
const { getSupabaseOrigin } = require('../dist/supabase/supabase-origin.js');
const keyPattern = /^[a-f0-9-]{36}\/[a-f0-9-]{36}\.(?:jpg|png)$/;

async function cleanup() {
  const config = new ConfigService();
  const client = createClient(
    getSupabaseOrigin(config),
    config.getOrThrow('SUPABASE_SERVICE_ROLE_KEY'),
    {
      auth: {
        persistSession: false,
        autoRefreshToken: false,
        detectSessionInUrl: false,
      },
    },
  );
  const { data, error } = await client.rpc('close_stale_listing_photo_uploads');
  if (error || !Array.isArray(data))
    throw new Error('Could not select closed uploads');
  const paths = data.map((row) => row.object_path);
  if (
    paths.length > 50 ||
    paths.some((path) => typeof path !== 'string' || !keyPattern.test(path))
  ) {
    throw new Error('Unexpected quarantine keys');
  }
  if (paths.length) {
    const removed = await client.storage
      .from('listing-photo-quarantine')
      .remove(paths);
    if (removed.error) throw new Error('Could not remove closed uploads');
  }
  console.log(`Processed ${paths.length} closed listing photo uploads.`);
}

cleanup().catch(() => {
  process.stderr.write(
    'Listing photo storage cleanup failed. The next run can retry.\n',
  );
  process.exitCode = 1;
});
