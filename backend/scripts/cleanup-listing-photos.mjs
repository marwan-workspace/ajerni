import { createRequire } from 'node:module';
import { ConfigService } from '@nestjs/config';
import { createClient } from '@supabase/supabase-js';

const require = createRequire(import.meta.url);
const { getSupabaseOrigin } = require('../dist/supabase/supabase-origin.js');
const keyPattern = /^[a-f0-9-]{36}\/[a-f0-9-]{36}\.(?:jpg|png)$/;

const scope = process.argv[2] ?? 'listing';
const targets = {
  listing: {
    rpc: 'close_stale_listing_photo_uploads',
    bucket: 'listing-photo-quarantine',
  },
  inspection: {
    rpc: 'close_stale_inspection_photo_uploads',
    bucket: 'inspection-evidence-quarantine',
  },
};

async function cleanup() {
  const target = Object.hasOwn(targets, scope) && targets[scope];
  if (!target) throw new Error('Unsupported photo cleanup scope');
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
  const { data, error } = await client.rpc(target.rpc);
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
    const removed = await client.storage.from(target.bucket).remove(paths);
    if (removed.error) throw new Error('Could not remove closed uploads');
  }
  console.log(`Processed ${paths.length} closed photo uploads.`);
}

cleanup().catch(() => {
  process.stderr.write(
    'Photo storage cleanup failed. The next run can retry.\n',
  );
  process.exitCode = 1;
});
