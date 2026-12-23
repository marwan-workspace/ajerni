import { seedGallery } from './seed-gallery.mjs';
import { createHash, randomUUID } from 'node:crypto';
import { existsSync, readFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { join } from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const repository = fileURLToPath(new URL('../../', import.meta.url));
const project = join(repository, '.ajerni-local-supabase');
const require = createRequire(join(repository, 'backend', 'package.json'));
const { createClient } = require('@supabase/supabase-js');
const sharp = require('sharp');

const SUPABASE_ORIGIN = 'http://127.0.0.1:54321';
const API_ORIGIN = 'http://127.0.0.1:3000/api/v1';

const assetsDir = join(repository, 'assets', 'images', 'listings');
const simulatedDir = join(repository, 'backend', 'scripts', 'listing-photos');

const asset = (name) => join(assetsDir, name);
const photo = (name) => join(simulatedDir, name);

// Deterministic photo plan for the synthetic GP1 owner catalog.
// Gallery slots can share source images. Do not alter them to suppress staff signals.
const CATALOG_PLANS = new Map([
  [
    '00dd7600-4452-4000-8000-000000000001',
    [
      { file: photo('amman_jubeiha_living.jpg'), caption: 'Bright living room near campus' },
      { file: photo('amman_shmeisani_bedroom.jpg'), caption: 'Furnished bedroom' },
      { file: photo('amman_bathroom_modern.jpg'), caption: 'Modern bathroom' },
    ],
  ],
  [
    '00dd7600-4452-4000-8000-000000000002',
    [
      { file: photo('amman_jubeiha_balcony.jpg'), caption: 'Spacious Jubeiha balcony' },
      { file: asset('l1.jpg'), caption: 'Sunlit living area' },
      { file: photo('amman_shmeisani_bedroom.jpg'), caption: 'Primary bedroom' },
      { file: photo('amman_bathroom_modern.jpg'), caption: 'Bathroom' },
    ],
  ],
  [
    '00dd7600-4452-4000-8000-000000000003',
    [
      { file: photo('amman_shmeisani_living.jpg'), caption: 'Furnished Shmeisani living room' },
      { file: photo('amman_shmeisani_bedroom.jpg'), caption: 'Quiet bedroom' },
      { file: photo('amman_bathroom_modern.jpg'), caption: 'Travertine bathroom' },
    ],
  ],
  [
    '00dd7600-4452-4000-8000-000000000004',
    [
      { file: asset('l2.jpg'), caption: 'Living and dining area' },
      { file: photo('amman_shmeisani_bedroom.jpg'), caption: 'Main bedroom' },
      { file: photo('amman_khalda_exterior.jpg'), caption: 'Quiet limestone building' },
    ],
  ],
  [
    '00dd7600-4452-4000-8000-000000000005',
    [
      { file: photo('amman_khalda_living.jpg'), caption: 'Sunny open living and dining room' },
      { file: photo('amman_jubeiha_balcony.jpg'), caption: 'Private balcony' },
      { file: photo('amman_shmeisani_bedroom.jpg'), caption: 'Bright bedroom' },
      { file: photo('amman_bathroom_modern.jpg'), caption: 'Bathroom' },
    ],
  ],
  [
    '00dd7600-4452-4000-8000-000000000006',
    [
      { file: photo('amman_khalda_exterior.jpg'), caption: 'Khalda limestone building with parking' },
      { file: asset('l3.jpg'), caption: 'Furnished family lounge' },
      { file: photo('amman_shmeisani_bedroom.jpg'), caption: 'Master bedroom' },
      { file: photo('amman_bathroom_modern.jpg'), caption: 'Modern bathroom' },
    ],
  ],
  [
    '00dd7600-4452-4000-8000-000000000007',
    [
      { file: photo('amman_abdoun_garden.jpg'), caption: 'Private Abdoun garden patio' },
      { file: asset('l4.jpg'), caption: 'Garden-view living area' },
      { file: photo('amman_shmeisani_bedroom.jpg'), caption: 'Bedroom suite' },
      { file: photo('amman_bathroom_modern.jpg'), caption: 'Travertine bath' },
    ],
  ],
  [
    '00dd7600-4452-4000-8000-000000000008',
    [
      { file: asset('l5.jpg'), caption: 'Panoramic Abdoun living room' },
      { file: photo('amman_abdoun_garden.jpg'), caption: 'Outdoor lounge' },
      { file: photo('amman_shmeisani_bedroom.jpg'), caption: 'Furnished master bedroom' },
      { file: photo('amman_bathroom_modern.jpg'), caption: 'En-suite bathroom' },
    ],
  ],
  [
    '00dd7600-4452-4000-8000-000000000009',
    [
      { file: asset('l6.jpg'), caption: 'Furnished Sweifieh living space' },
      { file: photo('amman_jubeiha_balcony.jpg'), caption: 'Sunlit balcony' },
      { file: photo('amman_bathroom_modern.jpg'), caption: 'Bathroom' },
    ],
  ],
  [
    '00dd7600-4452-4000-8000-000000000010',
    [
      { file: asset('l7.jpg'), caption: 'Sweifieh two-bedroom lounge' },
      { file: photo('amman_shmeisani_bedroom.jpg'), caption: 'Master bedroom' },
      { file: photo('amman_khalda_exterior.jpg'), caption: 'Elevator residential building' },
    ],
  ],
  [
    '00dd7600-4452-4000-8000-000000000011',
    [
      { file: asset('l8.jpg'), caption: 'Compact Jabal Amman interior' },
      { file: photo('amman_jabal_amman_terrace.jpg'), caption: 'Neighborhood balcony view' },
      { file: photo('amman_bathroom_modern.jpg'), caption: 'Compact modern bathroom' },
    ],
  ],
  [
    '00dd7600-4452-4000-8000-000000000012',
    [
      { file: photo('amman_jabal_amman_terrace.jpg'), caption: 'Jabal Amman stone terrace' },
      { file: photo('amman_shmeisani_living.jpg'), caption: 'Spacious living room' },
      { file: photo('amman_shmeisani_bedroom.jpg'), caption: 'Bedroom' },
      { file: photo('amman_bathroom_modern.jpg'), caption: 'Bathroom' },
    ],
  ],
]);

const extensionCovers = [
  photo('amman_jubeiha_living.jpg'), asset('l2.jpg'), photo('amman_khalda_living.jpg'),
  photo('amman_abdoun_garden.jpg'), asset('l6.jpg'), photo('amman_jabal_amman_terrace.jpg'),
];
const extensionPrefix = '00dd7601-4452-4000-8000-';
extensionCovers.forEach((file, i) => {
  CATALOG_PLANS.set(extensionPrefix + String(i + 1).padStart(12, '0'), [
    { file, caption: 'Apartment view · إطلالة على الشقة' },
    { file: photo('amman_shmeisani_bedroom.jpg'), caption: 'Bedroom · غرفة النوم' },
    { file: photo('amman_bathroom_modern.jpg'), caption: 'Bathroom · الحمام' },
  ]);
});

// Fallback plans by title prefix for non-UUID synthetic GP1 owner listings.
const FALLBACK_BY_TITLE = [
  {
    match: /Rainbow Street/i,
    photos: [
      { file: asset('l1.jpg'), caption: 'Rainbow Street apartment living room' },
      { file: photo('amman_jabal_amman_terrace.jpg'), caption: 'Limestone terrace view' },
      { file: photo('amman_bathroom_modern.jpg'), caption: 'Bathroom' },
    ],
  },
  {
    match: /Disposable Matrix Full-Lifecycle/i,
    photos: [
      { file: asset('l3.jpg'), caption: 'Khalda apartment interior' },
      { file: photo('amman_khalda_exterior.jpg'), caption: 'Building exterior' },
      { file: photo('amman_shmeisani_bedroom.jpg'), caption: 'Bedroom' },
    ],
  },
];

function getLocalSupabaseConfig() {
  const localConfig = join(project, 'supabase', 'config.toml');
  if (!existsSync(localConfig)) {
    throw new Error(
      'Disposable local Supabase project not found. Run node backend/scripts/local.mjs start first.',
    );
  }
  const result = spawnSync('supabase', ['status', '-o', 'env'], {
    cwd: project,
    encoding: 'utf8',
    windowsHide: true,
  });
  if (result.status !== 0) {
    throw new Error('Local Supabase is not running on http://127.0.0.1:54321.');
  }
  const status = Object.fromEntries(
    result.stdout
      .split(/\r?\n/)
      .map((line) => /^(\w+)="([^"\r\n]*)"$/.exec(line.trim()))
      .filter(Boolean)
      .map(([, k, v]) => [k, v]),
  );
  if (status.API_URL !== SUPABASE_ORIGIN || !status.ANON_KEY) {
    throw new Error('Refusing to seed outside disposable local Supabase (http://127.0.0.1:54321).');
  }
  return { anonKey: status.ANON_KEY };
}

async function prepareJpeg(filePath) {
  // Preserve repeated sources so staff can see genuine exact-photo reuse.
  return sharp(filePath)
    .resize({ width: 1200, height: 900, fit: 'inside', withoutEnlargement: true })
    .jpeg({ quality: 82, mozjpeg: true })
    .toBuffer();
}

async function apiJson(token, method, path, { body, headers = {} } = {}) {
  const res = await fetch(`${API_ORIGIN}/${path.join('/')}`, {
    method,
    headers: {
      Authorization: `Bearer ${token}`,
      ...(body !== undefined ? { 'Content-Type': 'application/json' } : {}),
      ...headers,
    },
    body: body !== undefined ? JSON.stringify(body) : undefined,
  });
  const text = await res.text();
  if (!res.ok) {
    throw new Error(`${method} /${path.join('/')} failed (${res.status})`);
  }
  return text ? JSON.parse(text) : null;
}

async function uploadToQuarantine(anonKey, token, propertyId, uploadId, bytes) {
  const url = `${SUPABASE_ORIGIN}/storage/v1/object/listing-photo-quarantine/${propertyId}/${uploadId}.jpg`;
  const res = await fetch(url, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${token}`,
      apikey: anonKey,
      'Content-Type': 'image/jpeg',
    },
    body: bytes,
  });
  if (!res.ok) {
    throw new Error(`Storage upload failed (${res.status})`);
  }
}

async function main() {
  const { anonKey } = getLocalSupabaseConfig();

  // Verify local NestJS API is reachable on loopback only.
  const health = await fetch(`${API_ORIGIN}/health`);
  if (!health.ok) {
    throw new Error(`Local API at ${API_ORIGIN} is not healthy (${health.status}).`);
  }

  const usersFile = join(project, 'gp1-fixture-users.json');
  if (!existsSync(usersFile)) {
    throw new Error('Missing gp1-fixture-users.json. Run node backend/scripts/local.mjs seed first.');
  }
  const users = JSON.parse(readFileSync(usersFile, 'utf8'));
  const supa = createClient(SUPABASE_ORIGIN, anonKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const signIn = await supa.auth.signInWithPassword({
    email: users.owner.email,
    password: users.owner.password,
  });
  if (signIn.error || !signIn.data.session?.access_token) {
    throw new Error('Synthetic owner sign-in failed.');
  }
  const ownerToken = signIn.data.session.access_token;

  // Read all available owner listings (paginated).
  const owned = [];
  let cursor = null;
  do {
    const query = cursor ? `status=available&cursor=${encodeURIComponent(cursor)}` : 'status=available';
    const res = await fetch(`${API_ORIGIN}/properties/mine?${query}`, {
      headers: { Authorization: `Bearer ${ownerToken}` },
    });
    if (!res.ok) throw new Error(`GET /properties/mine failed (${res.status})`);
    const page = await res.json();
    owned.push(...page.items);
    cursor = page.nextCursor;
  } while (cursor);

  const summary = {
    environment: 'disposable-local',
    eligibleOwnerListings: 0,
    listingsWithCovers: 0,
    totalGalleryPhotos: 0,
    uploadedNow: 0,
    skippedExistingListings: 0,
    unsupportedListings: 0,
    failedUploads: [],
    uniqueUploadSha256Count: 0,
  };
  const uploadedDigests = new Set();

  for (const item of owned) {
    if (process.argv.includes('--extension-only') && !item.id.startsWith(extensionPrefix)) continue;
    let plan = CATALOG_PLANS.get(item.id);
    if (!plan) {
      const fb = FALLBACK_BY_TITLE.find((entry) => entry.match.test(item.title));
      plan = fb?.photos;
    }
    if (!plan) {
      summary.unsupportedListings++;
      continue;
    }
    summary.eligibleOwnerListings++;

    const existing = await apiJson(ownerToken, 'GET', ['properties', 'mine', item.id, 'photos']);
    if (!Array.isArray(existing?.items)) throw new Error('Unexpected gallery response.');
    const existingItems = existing.items;
    if (existingItems.length >= plan.length) {
      summary.skippedExistingListings++;
      summary.listingsWithCovers++;
      summary.totalGalleryPhotos += existingItems.length;
      continue;
    }

    try {
      await seedGallery(existingItems, plan, async (spec) => {
        const bytes = await prepareJpeg(spec.file);
        const digest = createHash('sha256').update(bytes).digest('hex');
        uploadedDigests.add(digest);

        const reservation = await apiJson(
          ownerToken,
          'POST',
          ['properties', 'mine', item.id, 'photo-uploads'],
          {
            headers: { 'Idempotency-Key': randomUUID() },
            body: { contentType: 'image/jpeg' },
          },
        );
        if (reservation.status === 'reserved') {
          await uploadToQuarantine(anonKey, ownerToken, item.id, reservation.id, bytes);
        }
        const finalized = await apiJson(ownerToken, 'PUT', [
          'properties',
          'mine',
          item.id,
          'photos',
          reservation.id,
          'finalize',
        ]);
        if (spec.caption) {
          await apiJson(ownerToken, 'PUT', [
            'properties',
            'mine',
            item.id,
            'photos',
            finalized.id,
            'caption',
          ], { body: { caption: spec.caption } });
        }
        summary.uploadedNow++;
      });
      summary.listingsWithCovers++;
      summary.totalGalleryPhotos += plan.length;
    } catch (err) {
      summary.failedUploads.push({
        propertyId: item.id,
        error: err.message,
      });
    }
  }
  summary.uniqueUploadSha256Count = uploadedDigests.size;

  // Verify public discovery response & staff False Listings Detection signals.
  const pubRes = await fetch(`${API_ORIGIN}/properties?limit=50`);
  if (!pubRes.ok) throw new Error(`Public discovery failed (${pubRes.status})`);
  const pub = await pubRes.json();
  summary.publicListingsReturned = pub.items.length;
  summary.publicListingsWithCoverPhotoId = pub.items.filter((p) => Boolean(p.coverPhotoId)).length;

  await supa.auth.signOut({ scope: 'local' });
  const staffSignIn = await supa.auth.signInWithPassword({
    email: users.reviewer.email,
    password: users.reviewer.password,
  });
  if (staffSignIn.error || !staffSignIn.data.session?.access_token) {
    throw new Error('Staff verification unavailable.');
  }
  const signals = await apiJson(
    staffSignIn.data.session.access_token,
    'GET',
    ['moderation', 'listing-reports', 'false-listing-signals'],
  );
  if (!Array.isArray(signals?.items)) throw new Error('Unexpected staff response.');
  summary.falseListingSignalsCount = signals.items.length;

  await supa.auth.signOut({ scope: 'local' });
  console.log(JSON.stringify(summary, null, 2));
  if (summary.failedUploads.length > 0) {
    process.exitCode = 1;
  }
}

main().catch((err) => {
  console.error(err.message ?? err);
  process.exitCode = 1;
});
