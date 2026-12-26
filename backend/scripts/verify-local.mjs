import assert from 'node:assert/strict';
import { spawn, spawnSync } from 'node:child_process';
import { createHash, randomBytes, randomUUID } from 'node:crypto';
import { once } from 'node:events';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';
import { NestFactory } from '@nestjs/core';
import { FastifyAdapter } from '@nestjs/platform-fastify';
import { createClient } from '@supabase/supabase-js';
import sharp from 'sharp';

const pixel = Buffer.from(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jP1sAAAAASUVORK5CYII=',
  'base64',
);

function checked(label, result) {
  if (result.error) throw new Error(`${label}: ${result.error.message}`);
  return result.data;
}

function localFixtureSql(sql) {
  const result = spawnSync(
    'docker',
    [
      'exec',
      '-i',
      'supabase_db_ajerni-local',
      'psql',
      '-Xq',
      '-v',
      'ON_ERROR_STOP=1',
      '-U',
      'postgres',
    ],
    { input: sql, encoding: 'utf8' },
  );
  assert.equal(result.status, 0, result.stderr || result.error?.message);
  return { error: null };
}

// Only the local smoke accounts' processed rows enter memory. Never restore raw
// uploads or write the snapshot to disk. A second connection enforces the same
// row constraints on an isolated copy and rolls back even on failure.
function verifyPhotoRestore(kind, id, delivered) {
  assert.match(id, /^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i);
  assert.ok(kind === 'inspection' || kind === 'maintenance');
  const [table, key] =
    kind === 'inspection'
      ? ['ajerni_internal.inspection_photo_results', 'upload_id']
      : ['ajerni_internal.maintenance_photos', 'id'];
  function psql(commands, input) {
    const result = spawnSync(
      'docker',
      [
        'exec',
        '-i',
        'supabase_db_ajerni-local',
        'psql',
        '-XqAt',
        '-v',
        'ON_ERROR_STOP=1',
        '-U',
        'postgres',
        ...commands.flatMap((command) => ['-c', command]),
      ],
      { input, timeout: 15000, maxBuffer: 1024 * 1024 },
    );
    // Keep binary payloads and database row details out of console output.
    assert.equal(result.status, 0, `${kind} photo recovery failed`);
    return result.stdout;
  }

  const backup = psql([
    `COPY (SELECT * FROM ${table} WHERE ${key} = '${id}') TO STDOUT (FORMAT binary)`,
  ]);
  const digest = psql(
    [
      `BEGIN; CREATE TEMP TABLE restored (LIKE ${table} INCLUDING ALL)`,
      'COPY restored FROM STDIN (FORMAT binary)',
      `SELECT encode(sha256(webp),'hex') FROM restored WHERE ${key} = '${id}'`,
      'ROLLBACK',
    ],
    backup,
  )
    .toString('utf8')
    .trim();
  assert.equal(digest, createHash('sha256').update(delivered).digest('hex'));
  console.log(`Verified ${kind} photo restore against participant download`);
}

async function verifyMobileRepositories(fixtures) {
  const command = ['test', '--no-pub', 'test/local_connected_smoke_test.dart'];
  const windows = process.platform === 'win32';
  const options = {
    cwd: fileURLToPath(new URL('../../', import.meta.url)),
    env: {
      ...Object.fromEntries(
        Object.entries(process.env).filter(
          ([key]) => !/^(SUPABASE_|AJERNI_)/i.test(key),
        ),
      ),
      ...fixtures,
    },
    stdio: 'inherit',
    // On Windows the shell timeout can trigger fixture cleanup while Dart
    // is still completing the signing and email round trips on a busy host.
    timeout: windows ? 300_000 : 120_000,
  };
  const child = windows
    ? spawn(`flutter ${command.join(' ')}`, { ...options, shell: true })
    : spawn('flutter', command, options);
  const [code] = await once(child, 'exit');
  assert.equal(code, 0, 'Connected Flutter smoke check failed');
}

export async function verifyLocalServices(config, { withMobile = false } = {}) {
  const origin = config.SUPABASE_URL;
  assert.equal(origin, 'http://127.0.0.1:54321');
  const require = createRequire(import.meta.url);
  const { AppModule } = require('../dist/app.module.js');
  const { configureApp } = require('../dist/http/configure-app.js');
  const app = await NestFactory.create(AppModule, new FastifyAdapter(), {
    abortOnError: false,
    logger: ['error'],
  });
  configureApp(app);
  const options = { auth: { persistSession: false, autoRefreshToken: false } };
  const admin = createClient(origin, config.SUPABASE_SERVICE_ROLE_KEY, options);
  const undo = [];

  async function request(
    path,
    status,
    token,
    body,
    key,
    method = body ? 'POST' : 'GET',
  ) {
    const headers = {};
    if (token) headers.Authorization = `Bearer ${token}`;
    if (key) headers['Idempotency-Key'] = key;
    if (body) headers['Content-Type'] = 'application/json';
    const response = await fetch(`${await app.getUrl()}/api/v1${path}`, {
      method,
      headers,
      body: body && JSON.stringify(body),
      redirect: 'error',
      signal: AbortSignal.timeout(8000),
    }).catch((error) => {
      if (error.name === 'TimeoutError') {
        const route = path.split('?')[0].replace(/[0-9a-f-]{36}/gi, ':id');
        console.error('Local service timeout', method, route);
      }
      throw error;
    });
    const payload = response.status === 204 ? null : await response.json();
    assert.equal(
      response.status,
      status,
      `${path}: ${response.status} ${JSON.stringify(payload)}`,
    );
    return payload;
  }

  async function createAuthUser() {
    const suffix = randomBytes(8).toString('hex');
    const email = `ajerni-${suffix}@example.test`;
    const password = `Aa1!${randomUUID()}`;
    const { user } = checked(
      'Create synthetic user',
      await admin.auth.admin.createUser({
        email,
        password,
        email_confirm: true,
      }),
    );
    undo.unshift(() => admin.auth.admin.deleteUser(user.id));
    return { id: user.id, email, password };
  }

  async function createAccount(role) {
    const user = await createAuthUser();
    const client = createClient(origin, config.SUPABASE_ANON_KEY, options);
    const { session } = checked(
      'Sign in to local Auth',
      await client.auth.signInWithPassword({
        email: user.email,
        password: user.password,
      }),
    );
    const token = session.access_token;
    const payload = { fullName: `Smoke test ${role}` };
    const profile = await request(
      '/profiles/me',
      200,
      token,
      payload,
      undefined,
      'PUT',
    );
    assert.equal(profile.id, user.id);
    assert.equal(profile.role, 'tenant');
    assert.equal(profile.is_verified, false);
    assert.deepEqual(
      await request('/profiles/me', 200, token, payload, undefined, 'PUT'),
      profile,
    );
    await request(
      '/profiles/me',
      409,
      token,
      { fullName: 'Second name' },
      undefined,
      'PUT',
    );
    return { ...user, token, client };
  }

  async function createVerifiedLessor(name) {
    const actor = await createAccount(name);
    assert.match(actor.id, /^[a-f0-9-]{36}$/);
    localFixtureSql(
      `update public.profiles set role='lessor', is_verified=true where id='${actor.id}'`,
    );
    return actor;
  }

  async function verifyListingPhotoUpload(propertyId, owner, outsider) {
    const route = `/properties/mine/${propertyId}/photo-uploads`;
    const key = randomUUID();
    const contentType = 'image/png';
    const input = { contentType };
    const source = await sharp({
      create: { width: 24, height: 16, channels: 3, background: 'white' },
    })
      .png()
      .toBuffer();
    await request(route, 401, undefined, input, key);
    await request(route, 404, outsider.token, input, key);
    const reserved = await request(route, 201, owner.token, input, key);
    undo.unshift(() =>
      admin.from('listing_photo_uploads').delete().eq('id', reserved.id),
    );
    assert.equal(reserved.bucket, 'listing-photo-quarantine');
    assert.equal(reserved.propertyId, propertyId);
    assert.equal(reserved.status, 'reserved');
    assert.deepEqual(
      await request(route, 201, owner.token, input, key),
      reserved,
    );
    await request(route, 409, owner.token, { contentType: 'image/jpeg' }, key);

    const bucket = owner.client.storage.from(reserved.bucket);
    const outsiderBucket = outsider.client.storage.from(reserved.bucket);
    const path = reserved.objectPath;
    undo.unshift(() => admin.storage.from(reserved.bucket).remove([path]));
    assert.ok(
      (await outsiderBucket.upload(path, pixel, { contentType })).error,
    );
    assert.ok((await bucket.createSignedUploadUrl(path)).error);
    assert.ok(
      (await bucket.upload(path, pixel, { contentType: 'application/pdf' }))
        .error,
    );
    assert.ok(
      (await bucket.upload(path, Buffer.alloc(5242881), { contentType })).error,
    );
    checked(
      'Upload a listing photo into the private bucket',
      await bucket.upload(path, source, { contentType }),
    );

    const receiptPath = `${route}/${reserved.id}`;
    assert.equal(
      (await request(receiptPath, 200, owner.token)).status,
      'quarantined',
    );
    await request(receiptPath, 404, outsider.token);
    assert.ok((await bucket.download(path)).error);
    assert.ok((await outsiderBucket.download(path)).error);
    assert.ok((await bucket.createSignedUrl(path, 60)).error);
    assert.ok(
      (await bucket.upload(path, pixel, { contentType, upsert: true })).error,
    );
    const publicUrl = bucket.getPublicUrl(path).data.publicUrl;
    assert.ok(
      !(await fetch(publicUrl, { signal: AbortSignal.timeout(8000) })).ok,
    );

    const ownerGallery = `/properties/mine/${propertyId}/photos`;
    const publicGallery = `/properties/${propertyId}/photos`;
    const finalize = `${ownerGallery}/${reserved.id}/finalize`;
    await request(finalize, 401, undefined, undefined, undefined, 'PUT');
    await request(finalize, 404, outsider.token, undefined, undefined, 'PUT');
    const photo = await request(
      finalize,
      200,
      owner.token,
      undefined,
      undefined,
      'PUT',
    );
    assert.match(photo.id, /^[a-f0-9-]{36}$/);
    undo.unshift(() =>
      localFixtureSql(
        `delete from ajerni_internal.listing_photos where id='${photo.id}';`,
      ),
    );
    assert.deepEqual(photo, { id: reserved.id, position: 1, caption: '' });
    assert.deepEqual(
      await request(finalize, 200, owner.token, undefined, undefined, 'PUT'),
      photo,
    );
    assert.equal(
      (await request(receiptPath, 200, owner.token)).status,
      'closed',
    );
    assert.ok((await admin.storage.from(reserved.bucket).download(path)).error);
    await request(
      `${ownerGallery}/${photo.id}/caption`,
      204,
      owner.token,
      { caption: 'Synthetic gallery photo' },
      undefined,
      'PUT',
    );
    await request(
      `${ownerGallery}/order`,
      204,
      owner.token,
      { ids: [photo.id] },
      undefined,
      'PUT',
    );
    assert.deepEqual(await request(publicGallery, 200), { items: [] });
    await request(`${publicGallery}/${photo.id}/content`, 404);
    const privateListing = '/properties/mine/' + propertyId;
    assert.equal((await request(privateListing, 200, owner.token)).coverPhotoId, photo.id);
    await request(privateListing, 404, outsider.token);
    await request(`${ownerGallery}/${photo.id}/content`, 404, outsider.token);
    const preview = await fetch(
      `${await app.getUrl()}/api/v1${ownerGallery}/${photo.id}/content`,
      {
        headers: { Authorization: `Bearer ${owner.token}` },
        signal: AbortSignal.timeout(8000),
      },
    );
    assert.equal(preview.status, 200);
    assert.match(preview.headers.get('content-type'), /^image\/webp/);
    assert.equal(
      (await sharp(Buffer.from(await preview.arrayBuffer())).metadata()).format,
      'webp',
    );

    const abandoned = await request(
      route,
      201,
      owner.token,
      input,
      randomUUID(),
    );
    assert.match(abandoned.id, /^[a-f0-9-]{36}$/);
    undo.unshift(() =>
      admin.from('listing_photo_uploads').delete().eq('id', abandoned.id),
    );
    undo.unshift(() =>
      admin.storage.from(abandoned.bucket).remove([abandoned.objectPath]),
    );
    checked(
      'Upload an abandoned synthetic photo',
      await bucket.upload(abandoned.objectPath, source, { contentType }),
    );
    localFixtureSql(
      `update public.listing_photo_uploads set expires_at=clock_timestamp()-interval '25 hours' where id='${abandoned.id}';`,
    );
    const closed = checked(
      'Close the expired upload',
      await admin.rpc('close_stale_listing_photo_uploads'),
    );
    assert.deepEqual(closed, [{ object_path: abandoned.objectPath }]);
    checked(
      'Remove closed raw bytes',
      await admin.storage
        .from(abandoned.bucket)
        .remove(closed.map((entry) => entry.object_path)),
    );
    const finalReceipt = await request(
      `${route}/${abandoned.id}`,
      200,
      owner.token,
    );
    assert.equal(finalReceipt.status, 'closed');
    assert.ok(
      (await bucket.upload(abandoned.objectPath, source, { contentType }))
        .error,
    );
    return photo.id;
  }

  async function createReviewer(name) {
    const reviewer = await createAccount(name);
    assert.match(reviewer.id, /^[a-f0-9-]{36}$/);
    localFixtureSql(
      `insert into ajerni_internal.listing_report_reviewers(profile_id) values ('${reviewer.id}')`,
    );
    undo.unshift(() =>
      localFixtureSql(
        `delete from ajerni_internal.listing_report_reviewers where profile_id='${reviewer.id}'`,
      ),
    );
    return reviewer;
  }

  try {
    await app.listen(0, '127.0.0.1');
    assert.equal((await request('/health', 200)).status, 'ok');
    assert.deepEqual(await request('/health/ready', 200), { status: 'ready' });
    const lessor = await createAccount('lessor');
    const tenant = await createAccount('tenant');
    for (const account of [lessor, tenant]) {
      const profile = await request('/profiles/me', 200, account.token);
      assert.equal(profile.id, account.id);
      assert.equal(
        'phone_number' in profile || 'national_id' in profile,
        false,
      );
    }
    await request('/profiles/me', 401);
    const originalTenant = await request('/profiles/me', 200, tenant.token);
    const privatePath = '/profiles/me/details';
    await request(privatePath, 401);
    const oldDetails = await request(privatePath, 200, tenant.token);
    const ownerDetails = await request(privatePath, 200, lessor.token);
    const changes = { fullName: 'Private profile', mobile: '+962790000068', city: 'Irbid' };
    for (const extra of [{ role: 'admin' }, { id: lessor.id }, { mobile: '123' }]) {
      await request(privatePath, 400, tenant.token, { ...changes, ...extra }, undefined, 'PUT');
    }
    assert.deepEqual(await request(privatePath, 200, tenant.token, changes, undefined, 'PUT'), changes);
    assert.deepEqual(await request(privatePath, 200, tenant.token), changes);
    assert.deepEqual(await request(privatePath, 200, lessor.token), ownerDetails);
    await request(privatePath, 200, tenant.token, oldDetails, undefined, 'PUT');
    const renamed = await request(
      '/profiles/me',
      200,
      tenant.token,
      { fullName: '  ملف تجريبي  ' },
      undefined,
      'PATCH',
    );
    assert.deepEqual(renamed, { ...originalTenant, full_name: 'ملف تجريبي' });
    assert.deepEqual(await request('/profiles/me', 200, tenant.token), renamed);
    await request(
      '/profiles/me',
      400,
      tenant.token,
      { fullName: 'Invalid', role: 'admin' },
      undefined,
      'PATCH',
    );
    const others = checked(
      'Profile row isolation',
      await tenant.client.from('profiles').select('id').eq('id', lessor.id),
    );
    assert.deepEqual(others, []);
    const privateProfile = await tenant.client
      .from('profiles')
      .select('phone_number,national_id')
      .eq('id', tenant.id);
    assert.equal(privateProfile.error?.code, '42501');

    const propertyId = randomUUID();
    checked(
      'Create synthetic listing',
      await admin.from('properties').insert({
        id: propertyId,
        owner_id: lessor.id,
        title: 'Smoke test listing',
        city: 'Amman',
        address_line: 'Synthetic private address',
        listing_purpose: 'rent',
        rental_price_monthly: 350,
        status: 'available',
      }),
    );
    undo.unshift(() => admin.from('properties').delete().eq('id', propertyId));
    const listing = await request(`/properties/${propertyId}`, 200);
    assert.equal(listing.id, propertyId);
    assert.equal('address_line' in listing || 'owner_id' in listing, false);

    const ownedPath = `/properties/mine/${propertyId}`;
    const owned = await request(ownedPath, 200, lessor.token);
    assert.equal(owned.addressLine, 'Synthetic private address');
    assert.equal(owned.status, 'available');
    await request(ownedPath, 404, tenant.token);
    await request('/properties/mine', 401);
    assert.ok(
      (
        await request('/properties/mine?status=available', 200, lessor.token)
      ).items.some((item) => item.id === propertyId),
    );

    const archiveId = randomUUID();
    checked(
      'Create archival fixture',
      await admin.from('properties').insert({
        id: archiveId,
        owner_id: lessor.id,
        title: 'Smoke archive fixture',
        city: 'Amman',
        address_line: 'Synthetic archive address',
        latitude: 31.960152,
        longitude: 35.975453,
        listing_purpose: 'rent',
        rental_price_monthly: 350,
        status: 'available',
      }),
    );
    undo.unshift(() => admin.from('properties').delete().eq('id', archiveId));
    const archivePath = `/properties/mine/${archiveId}`;
    const discoveryPath = `${archivePath}/discovery`;
    await request(discoveryPath, 401);
    await request(discoveryPath, 404, tenant.token);
    assert.deepEqual(await request(discoveryPath, 200, lessor.token), {
      neighborhood: null,
      amenities: [],
      latitudeE2: null,
      longitudeE2: null,
    });
    const pin = { latitudeE2: 3194, longitudeE2: 3592 };
    const settings = {
      neighborhood: 'Synthetic district',
      amenities: ['parking'],
      ...pin,
    };
    await request(discoveryPath, 404, tenant.token, settings, undefined, 'PUT');
    await request(
      discoveryPath,
      400,
      lessor.token,
      { ...settings, latitudeE2: 3195 },
      undefined,
      'PUT',
    );
    await request(discoveryPath, 204, lessor.token, settings, undefined, 'PUT');
    const mapQuery =
      '/properties?neighborhood=synthetic%20district&amenities=parking&centerLatitudeE2=3194&centerLongitudeE2=3592&radiusKm=5&purpose=rent&minPriceJod=350&maxPriceJod=350';
    const publicMapListing = (await request(mapQuery, 200)).items.find(
      (item) => item.id === archiveId,
    );
    assert.deepEqual(publicMapListing?.mapPin, pin);
    assert.deepEqual(publicMapListing.monthlyRent, {
      amount: '350.000',
      currency: 'JOD',
    });
    assert.ok(
      ['addressLine', 'ownerId', 'latitude', 'longitude'].every(
        (field) => !(field in publicMapListing),
      ),
    );
    await request('/properties?centerLatitudeE2=3194&radiusKm=5', 400);
    await request(
      discoveryPath,
      204,
      lessor.token,
      { ...settings, latitudeE2: null, longitudeE2: null },
      undefined,
      'PUT',
    );
    assert.ok(
      !(await request(mapQuery, 200)).items.some(
        (item) => item.id === archiveId,
      ),
    );
    assert.equal(
      (await request(`/properties/${archiveId}`, 200)).mapPin,
      undefined,
    );
    const favoritePath = `/favorites/${archiveId}`;
    await request('/favorites', 401);
    await Promise.all([
      request(favoritePath, 204, tenant.token, undefined, undefined, 'PUT'),
      request(favoritePath, 204, tenant.token, undefined, undefined, 'PUT'),
    ]);
    const favoritePage = await request('/favorites', 200, tenant.token);
    assert.equal(
      favoritePage.items.filter((item) => item.id === archiveId).length,
      1,
    );
    assert.equal('addressLine' in favoritePage.items[0], false);
    assert.deepEqual(
      (await request('/favorites', 200, lessor.token)).items,
      [],
    );
    const collections = '/favorites/collections';
    const collectionId = randomUUID();
    const collection = `${collections}/${collectionId}`;
    await request(collections, 401);
    await request(
      collection,
      204,
      tenant.token,
      { name: 'Archive shortlist' },
      undefined,
      'PUT',
    );
    await request(
      collection,
      204,
      tenant.token,
      { name: 'Archive shortlist' },
      undefined,
      'PUT',
    );
    await request(
      `${collection}/listings/${archiveId}`,
      204,
      tenant.token,
      undefined,
      undefined,
      'PUT',
    );
    await request(`${collection}/listings`, 404, lessor.token);
    assert.deepEqual(
      await request(
        `${collections}?propertyId=${archiveId}`,
        200,
        tenant.token,
      ),
      {
        items: [
          {
            id: collectionId,
            name: 'Archive shortlist',
            listingCount: 1,
            containsListing: true,
          },
        ],
      },
    );
    await request(
      `${archivePath}/archive`,
      404,
      tenant.token,
      undefined,
      undefined,
      'POST',
    );
    await Promise.all([
      request(
        `${archivePath}/archive`,
        204,
        lessor.token,
        undefined,
        undefined,
        'POST',
      ),
      request(
        `${archivePath}/archive`,
        204,
        lessor.token,
        undefined,
        undefined,
        'POST',
      ),
    ]);
    assert.equal(
      (await request(archivePath, 200, lessor.token)).status,
      'archived',
    );
    await request(`/properties/${archiveId}`, 404);
    assert.deepEqual(
      await request(`${collection}/listings`, 200, tenant.token),
      { items: [], nextCursor: null },
    );
    await request(
      collection,
      204,
      tenant.token,
      undefined,
      undefined,
      'DELETE',
    );
    assert.deepEqual(
      (await request('/favorites', 200, tenant.token)).items,
      [],
    );
    await request(
      favoritePath,
      204,
      tenant.token,
      undefined,
      undefined,
      'DELETE',
    );
    await request(favoritePath, 404, tenant.token, undefined, undefined, 'PUT');

    const searches = '/saved-searches';
    const searchId = randomUUID();
    const searchPath = `${searches}/${searchId}`;
    const searchFilters = {
      name: 'Synthetic Amman rentals',
      city: 'Amman',
      purpose: 'rent',
      minPriceJod: '350.250',
      maxPriceJod: '410.500',
    };
    await request(searches, 401);
    await request(
      searchPath,
      400,
      tenant.token,
      {
        name: searchFilters.name,
        minPriceJod: searchFilters.minPriceJod,
      },
      undefined,
      'PUT',
    );
    await Promise.all([
      request(searchPath, 204, tenant.token, searchFilters, undefined, 'PUT'),
      request(searchPath, 204, tenant.token, searchFilters, undefined, 'PUT'),
    ]);
    assert.deepEqual((await request(searches, 200, tenant.token)).items, [
      { id: searchId, ...searchFilters, alertsEnabled: false },
    ]);
    assert.deepEqual((await request(searches, 200, lessor.token)).items, []);
    const searchAlerts = `${searchPath}/alerts`;
    const setSearchAlerts = (search, token, enabled, status = 204) =>
      request(search, status, token, { enabled }, undefined, 'PUT');
    await setSearchAlerts(searchAlerts, undefined, true, 401);
    await setSearchAlerts(searchAlerts, lessor.token, true, 404);
    await setSearchAlerts(searchAlerts, tenant.token, 'true', 400);
    await Promise.all([
      setSearchAlerts(searchAlerts, tenant.token, true),
      setSearchAlerts(searchAlerts, tenant.token, true),
    ]);
    const otherMatchPath = `${searches}/${randomUUID()}`;
    await request(
      otherMatchPath,
      204,
      tenant.token,
      searchFilters,
      undefined,
      'PUT',
    );
    await setSearchAlerts(`${otherMatchPath}/alerts`, tenant.token, true);
    const publisher = await createVerifiedLessor('alert lessor');
    const alertListing = randomUUID();
    const afterOptOut = randomUUID();
    checked(
      'Create synthetic alert listings',
      await admin.from('properties').insert(
        [alertListing, afterOptOut].map((id) => ({
          id,
          owner_id: publisher.id,
          title: 'Saved search alert fixture',
          city: 'Amman',
          address_line: 'Synthetic private alert address',
          listing_purpose: 'rent',
          rental_price_monthly: 350.25,
          status: 'draft',
        })),
      ),
    );
    undo.unshift(() =>
      admin.from('properties').delete().in('id', [alertListing, afterOptOut]),
    );
    const galleryPhoto = await verifyListingPhotoUpload(
      alertListing,
      publisher,
      tenant,
    );
    const matchingNotices = async (token, id) =>
      (await request('/notifications', 200, token)).items.filter(
        (item) => item.kind === 'saved_search_match' && item.resourceId === id,
      );
    assert.deepEqual(await matchingNotices(tenant.token, alertListing), []);
    await request(
      `/properties/drafts/${alertListing}/publish`,
      204,
      publisher.token,
      undefined,
      undefined,
      'POST',
    );
    const gallery = await request(`/properties/${alertListing}/photos`, 200);
    assert.deepEqual(gallery.items, [
      { id: galleryPhoto, position: 1, caption: 'Synthetic gallery photo' },
    ]);
    const publicCard = await request(`/properties/${alertListing}`, 200);
    assert.equal(publicCard.coverPhotoId, galleryPhoto);
    for (const field of ['addressLine', 'ownerId', 'objectPath', 'imageBytes']) {
      assert.equal(field in publicCard, false);
    }
    const matches = await matchingNotices(tenant.token, alertListing);
    assert.equal(matches.length, 1);
    assert.deepEqual(await matchingNotices(lessor.token, alertListing), []);
    assert.deepEqual(await matchingNotices(publisher.token, alertListing), []);
    assert.equal(
      'addressLine' in matches[0] || 'recipientId' in matches[0],
      false,
    );
    await setSearchAlerts(searchAlerts, tenant.token, false);
    await setSearchAlerts(`${otherMatchPath}/alerts`, tenant.token, false);
    await request(
      `/properties/drafts/${afterOptOut}/publish`,
      204,
      publisher.token,
      undefined,
      undefined,
      'POST',
    );
    assert.deepEqual(await matchingNotices(tenant.token, afterOptOut), []);
    await request(
      otherMatchPath,
      204,
      tenant.token,
      undefined,
      undefined,
      'DELETE',
    );
    await request(
      searchPath,
      204,
      lessor.token,
      undefined,
      undefined,
      'DELETE',
    );
    const changedSearch = {
      ...searchFilters,
      name: 'Renamed synthetic search',
    };
    await request(
      searchPath,
      204,
      tenant.token,
      changedSearch,
      undefined,
      'PUT',
    );
    assert.deepEqual((await request(searches, 200, tenant.token)).items, [
      { id: searchId, ...changedSearch, alertsEnabled: false },
    ]);
    await request(
      searchPath,
      204,
      tenant.token,
      undefined,
      undefined,
      'DELETE',
    );
    await request(
      searchPath,
      204,
      tenant.token,
      undefined,
      undefined,
      'DELETE',
    );
    assert.deepEqual((await request(searches, 200, tenant.token)).items, []);

    const saleId = randomUUID();
    const dualId = randomUUID();
    checked(
      'Create public filter fixtures',
      await admin.from('properties').insert([
        {
          id: saleId,
          owner_id: lessor.id,
          title: 'Synthetic sale',
          city: 'Amman',
          address_line: 'Private sale address',
          listing_purpose: 'sale',
          sale_price: 41000.25,
          status: 'available',
        },
        {
          id: dualId,
          owner_id: lessor.id,
          title: 'Synthetic dual-purpose',
          city: 'Amman',
          address_line: 'Private dual address',
          listing_purpose: 'both',
          sale_price: 45000,
          rental_price_monthly: 350,
          status: 'available',
        },
      ]),
    );
    undo.unshift(() =>
      admin.from('properties').delete().in('id', [saleId, dualId]),
    );
    await request('/properties?minPriceJod=350.000', 400);
    await request(
      '/properties?purpose=rent&minPriceJod=350&maxPriceJod=300',
      400,
    );
    const rentals = await request(
      '/properties?city=Amman&purpose=rent&minPriceJod=350.000&maxPriceJod=350.000',
      200,
    );
    assert.ok(rentals.items.some((item) => item.id === propertyId));
    assert.ok(rentals.items.some((item) => item.id === dualId));
    assert.ok(
      rentals.items.every(
        (item) =>
          ![archiveId, saleId].includes(item.id) && !('addressLine' in item),
      ),
    );
    const sale = await request(
      '/properties?purpose=sale&minPriceJod=41000.250&maxPriceJod=41000.250',
      200,
    );
    assert.ok(sale.items.some((item) => item.id === saleId));
    assert.ok(sale.items.every((item) => item.id !== dualId));

    const reviewer = await createReviewer('reviewer');
    const appealReviewer = await createReviewer('appeal reviewer');
    {
      const duplicateListing = randomUUID();
      const duplicatePhoto = randomUUID();
      await localFixtureSql(`
        begin;
        insert into public.properties(id,owner_id,title,city,address_line,listing_purpose,rental_price_monthly,status)
        values ('${duplicateListing}','${publisher.id}','Duplicate photo fixture','Irbid','Synthetic private address','rent',350,'available');
        insert into public.listing_photo_uploads(id,property_id,owner_id,request_id,slot,content_type,expires_at,closed_at)
        values ('${duplicatePhoto}','${duplicateListing}','${publisher.id}',gen_random_uuid(),1,'image/png',now(),now());
        insert into ajerni_internal.listing_photos(id,property_id,position,image_bytes)
        select '${duplicatePhoto}','${duplicateListing}',1,image_bytes from ajerni_internal.listing_photos where id='${galleryPhoto}';
        commit;
      `);
      undo.unshift(() =>
        localFixtureSql(`
        begin;
        delete from ajerni_internal.listing_photos where id='${duplicatePhoto}';
        delete from public.listing_photo_uploads where id='${duplicatePhoto}';
        delete from public.properties where id='${duplicateListing}';
        commit;
      `),
      );
      const signalsPath = '/moderation/listing-reports/false-listing-signals';
      await request(signalsPath, 401);
      await request(signalsPath, 403, tenant.token);
      const galleryPath = signalsPath + '?include=gallery';
      await request(galleryPath, 401);
      await request(galleryPath, 403, tenant.token);
      await request(signalsPath + '?include=unknown', 400, reviewer.token);
      const galleryResult = await request(galleryPath, 200, reviewer.token);
      const result = await request(signalsPath, 200, reviewer.token);
      const fixture = result.items.find(
        ({ first, second }) =>
          [first.id, second.id].includes(alertListing) &&
          [first.id, second.id].includes(duplicateListing),
      );
      assert.equal(fixture?.reason, 'same_photo_different_city');
      assert.ok(galleryResult.items.some(item =>
        item.first.id === fixture.first.id && item.second.id === fixture.second.id &&
        item.reason === fixture.reason));
      assert.ok(
        [fixture.first, fixture.second].every(
          (listing) =>
            Object.keys(listing).sort().join(',') === 'city,id,title',
        ),
      );
    }
    const reportKey = randomUUID();
    const reportInput = {
      propertyId,
      reason: 'misleading_information',
      details: 'Synthetic listing concern',
    };
    const report = await request(
      '/listing-reports',
      201,
      tenant.token,
      reportInput,
      reportKey,
    );
    assert.match(report.id, /^[a-f0-9-]{36}$/);
    undo.unshift(() =>
      admin.from('listing_reports').delete().eq('id', report.id),
    );
    undo.unshift(() =>
      localFixtureSql(
        `delete from ajerni_internal.listing_report_decisions where report_id='${report.id}'`,
      ),
    );
    undo.unshift(() =>
      admin.from('listing_report_appeals').delete().eq('report_id', report.id),
    );
    undo.unshift(() =>
      localFixtureSql(
        `delete from ajerni_internal.listing_report_appeal_decisions where report_id='${report.id}'`,
      ),
    );
    assert.equal(report.status, 'submitted');
    assert.equal('details' in report, false);
    assert.deepEqual(
      await request(
        '/listing-reports',
        201,
        tenant.token,
        reportInput,
        reportKey,
      ),
      report,
    );
    await request(
      '/listing-reports',
      409,
      tenant.token,
      { ...reportInput, reason: 'other' },
      reportKey,
    );
    assert.deepEqual(
      (await request('/listing-reports', 200, lessor.token)).items,
      [],
    );
    await request('/moderation/listing-reports', 403, lessor.token);

    // Existing fixtures can put the target beyond page one. Absence checks
    // must also traverse the full queue before concluding access is denied.
    async function findReport(path, token, field = 'id') {
      const seen = new Set();
      let url = path;
      for (;;) {
        const {items, nextCursor} = await request(url, 200, token);
        const match = items.find(item => item[field] === report.id);
        if (match || nextCursor === null) return match;
        assert.ok(typeof nextCursor === 'string' && nextCursor.length > 0);
        assert.ok(!seen.has(nextCursor), 'Repeated moderation cursor');
        seen.add(nextCursor);
        url = path + (path.includes('?') ? '&' : '?') + 'cursor=' + encodeURIComponent(nextCursor);
      }
    }
    const queue = '/moderation/listing-reports';
    await request(`${queue}/access`, 401);
    assert.deepEqual(await request(`${queue}/access`, 200, lessor.token), {
      allowed: false,
    });
    assert.deepEqual(await request(`${queue}/access`, 200, reviewer.token), {
      allowed: true,
    });
    const pending = await findReport(queue, reviewer.token);
    assert.equal(pending?.details, reportInput.details);
    assert.equal('reporterId' in pending, false);
    const decision = {
      decision: 'dismissed',
      rationale: 'Synthetic human review',
    };
    const decisionRoute = `${queue}/${report.id}/decision`;
    await request(decisionRoute, 403, tenant.token, decision);
    await Promise.all([
      request(decisionRoute, 204, reviewer.token, decision),
      request(decisionRoute, 204, reviewer.token, decision),
    ]);
    const reviewed = await findReport(`${queue}?status=dismissed`, reviewer.token);
    assert.equal(reviewed?.reviewedBy, reviewer.id);
    assert.equal(reviewed?.rationale, decision.rationale);
    const appealPath = `/listing-reports/${report.id}/appeal`;
    const grounds = {
      grounds: 'Synthetic evidence needs an independent review',
    };
    const [appeal, retry] = await Promise.all([
      request(appealPath, 200, tenant.token, grounds, undefined, 'PUT'),
      request(appealPath, 200, tenant.token, grounds, undefined, 'PUT'),
    ]);
    assert.deepEqual(appeal, retry);
    assert.equal(appeal.status, 'submitted');
    assert.equal('grounds' in appeal, false);
    await request(appealPath, 404, lessor.token);
    await request(
      appealPath,
      409,
      tenant.token,
      { grounds: 'Different grounds' },
      undefined,
      'PUT',
    );

    const appealQueue = '/moderation/listing-report-appeals';
    const previousReview = await findReport(appealQueue, reviewer.token, 'reportId');
    assert.equal(previousReview, undefined);
    const appealItem = await findReport(appealQueue, appealReviewer.token, 'reportId');
    assert.equal(appealItem?.dismissalRationale, decision.rationale);
    assert.equal(appealItem?.grounds, grounds.grounds);
    assert.equal('reporterId' in appealItem, false);
    const appealDecision = {
      decision: 'escalated',
      rationale: 'Independent review found new evidence',
    };
    const appealDecisionRoute = `${appealQueue}/${report.id}/decision`;
    await request(appealDecisionRoute, 404, reviewer.token, appealDecision);
    await Promise.all([
      request(appealDecisionRoute, 204, appealReviewer.token, appealDecision),
      request(appealDecisionRoute, 204, appealReviewer.token, appealDecision),
    ]);
    assert.equal(
      (await request(appealPath, 200, tenant.token)).status,
      'escalated',
    );
    const appealedReport = await findReport(`${queue}?status=escalated`, appealReviewer.token);
    assert.equal(appealedReport?.reviewedBy, appealReviewer.id);
    assert.equal(appealedReport?.rationale, appealDecision.rationale);
    const reportReceipt = await findReport('/listing-reports', tenant.token);
    assert.equal(reportReceipt?.status, 'escalated');
    assert.equal('rationale' in reportReceipt, false);
    await request(`/properties/${propertyId}`, 200);

    const conversation = await request('/conversations', 201, tenant.token, {
      propertyId,
    });
    undo.unshift(() =>
      admin.from('listing_conversations').delete().eq('id', conversation.id),
    );

    {
      const evidenceMessage = await request(
        '/conversations/' + conversation.id + '/messages',
        201,
        lessor.token,
        { body: 'Synthetic message for staff review' },
        randomUUID(),
      );
      undo.unshift(() =>
        admin.from('listing_messages').delete().eq('id', evidenceMessage.id),
      );

      const conversationReports = '/conversation-reports';
      const conversationReportKey = randomUUID();
      const reportInput = {
        conversationId: conversation.id,
        kind: 'message',
        messageId: evidenceMessage.id,
        reason: 'other',
        details: 'Synthetic reporter context',
      };
      await request(conversationReports, 401);
      await request(
        conversationReports,
        404,
        lessor.token,
        reportInput,
        randomUUID(),
      );
      await request(
        conversationReports,
        404,
        reviewer.token,
        reportInput,
        randomUUID(),
      );
      const reportedMessage = await request(
        conversationReports,
        201,
        tenant.token,
        reportInput,
        conversationReportKey,
      );
      assert.deepEqual(
        await request(
          conversationReports,
          201,
          tenant.token,
          reportInput,
          conversationReportKey,
        ),
        reportedMessage,
      );
      await request(
        conversationReports,
        201,
        tenant.token,
        {
          conversationId: conversation.id,
          kind: 'account',
          reason: 'suspected_fraud',
        },
        randomUUID(),
      );
      assert.equal(
        (await request(conversationReports, 200, lessor.token)).items.length,
        0,
      );
      await request(conversationReports + '/queue', 403, reviewer.token);
      localFixtureSql(
        "insert into ajerni_internal.conversation_report_reviewers(profile_id) values ('" +
          reviewer.id +
          "');",
      );
      undo.unshift(() =>
        localFixtureSql(
          "delete from ajerni_internal.conversation_reports where conversation_id='" +
            conversation.id +
            "';" +
            "delete from ajerni_internal.conversation_report_reviewers where profile_id='" +
            reviewer.id +
            "';",
        ),
      );
      const assignedQueue = await request(
        conversationReports + '/queue',
        200,
        reviewer.token,
      );
      const queued = assignedQueue.items.find(
        (item) => item.id === reportedMessage.id,
      );
      assert.equal(queued.evidence, 'Synthetic message for staff review');
      assert.equal(queued.subjectId, lessor.id);
      const decisionRoute =
        conversationReports + '/queue/' + reportedMessage.id;
      const decisionBody = {
        decision: 'escalated',
        rationale: 'Synthetic review complete',
      };
      await request(
        decisionRoute,
        204,
        reviewer.token,
        decisionBody,
        undefined,
        'PUT',
      );
      await request(
        decisionRoute,
        204,
        reviewer.token,
        decisionBody,
        undefined,
        'PUT',
      );
      const privateReceipt = (
        await request(conversationReports, 200, tenant.token)
      ).items.find((item) => item.id === reportedMessage.id);
      assert.equal(privateReceipt.status, 'escalated');
      assert.equal('evidence' in privateReceipt, false);
      assert.equal('rationale' in privateReceipt, false);
      assert.equal('subjectId' in privateReceipt, false);

      // Restore the shared conversation before the separate Flutter messaging fixture runs.
      localFixtureSql(
        "delete from ajerni_internal.conversation_reports where conversation_id='" +
          conversation.id +
          "';",
      );
      checked(
        'Remove synthetic report message',
        await admin
          .from('listing_messages')
          .delete()
          .eq('id', evidenceMessage.id),
      );
    }
    const viewing = await request(
      '/viewings',
      201,
      tenant.token,
      {
        conversationId: conversation.id,
        startsAt: new Date(Date.now() + 30 * 60 * 1000).toISOString(),
        durationMinutes: 30,
      },
      randomUUID(),
    );
    undo.unshift(() =>
      admin
        .from('viewing_appointments')
        .delete()
        .eq('conversation_id', conversation.id),
    );
    await request(
      `/viewings/${viewing.id}/confirm`,
      200,
      lessor.token,
      undefined,
      undefined,
      'POST',
    );
    const preferencesPath = '/notifications/preferences';
    const defaults = { viewingReminders: true, savedSearchAlerts: true, paymentDueReminders: true };
    const muted = { ...defaults, viewingReminders: false, paymentDueReminders: false };
    assert.deepEqual(
      await request(preferencesPath, 200, lessor.token),
      defaults,
    );
    assert.deepEqual(
      await request(
        preferencesPath,
        200,
        lessor.token,
        muted,
        undefined,
        'PUT',
      ),
      muted,
    );
    assert.deepEqual(await request(preferencesPath, 200, lessor.token), muted);
    assert.deepEqual(
      await request(preferencesPath, 200, lessor.token,
        { viewingReminders: false, savedSearchAlerts: true }, undefined, 'PUT'),
      muted,
    );
    assert.deepEqual(
      await request(preferencesPath, 200, tenant.token),
      defaults,
    );
    const unauthorizedDispatch = await tenant.client.rpc(
      'dispatch_viewing_reminders',
    );
    assert.equal(unauthorizedDispatch.error?.code, '42501');
    const batches = await Promise.all([
      admin.rpc('dispatch_viewing_reminders'),
      admin.rpc('dispatch_viewing_reminders'),
    ]);
    const deliveries = batches
      .map((result) => checked('Dispatch due viewing reminders', result))
      .sort();
    assert.deepEqual(deliveries, [0, 1]);
    for (const account of [lessor, tenant]) {
      const inbox = await request('/notifications', 200, account.token);
      const reminders = inbox.items.filter(
        (item) =>
          item.kind === 'viewing_reminder' && item.resourceId === viewing.id,
      );
      assert.equal(reminders.length, account === tenant ? 1 : 0);
      const viewingNotice =
        account === tenant ? 'viewing_confirmed' : 'viewing_requested';
      assert(
        inbox.items.some(
          (item) =>
            item.kind === viewingNotice && item.resourceId === viewing.id,
        ),
      );
    }

    const rateTenant = await createAccount('tenant');
    const rateConversation = await request(
      '/conversations',
      201,
      rateTenant.token,
      { propertyId },
    );
    undo.unshift(() =>
      admin
        .from('listing_conversations')
        .delete()
        .eq('id', rateConversation.id),
    );
    undo.unshift(() =>
      admin
        .from('listing_messages')
        .delete()
        .eq('conversation_id', rateConversation.id),
    );
    await localFixtureSql(`
      insert into public.listing_messages (conversation_id, sender_id, request_id, body)
      select '${rateConversation.id}', '${rateTenant.id}', gen_random_uuid(), 'Synthetic rate fixture ' || n
      from generate_series(1,29) n;
    `);
    const anchor = randomUUID();
    const latest = randomUUID();
    await localFixtureSql(`
      insert into public.notifications (id, recipient_id, event_key, kind, resource_id)
      values ('${anchor}', '${rateTenant.id}', 'smoke-inbox:${anchor}', 'message_received', '${rateConversation.id}');
      insert into public.notifications (id, recipient_id, event_key, kind, resource_id)
      values ('${latest}', '${rateTenant.id}', 'smoke-inbox:${latest}', 'message_received', '${rateConversation.id}');
    `);
    const outsideSnapshot = (await request('/notifications', 200, lessor.token))
      .items;
    const inboxReadAll = '/notifications/read-all';
    await request(inboxReadAll, 404, rateTenant.token, {
      throughId: outsideSnapshot[0].id,
    });
    await request(inboxReadAll, 204, rateTenant.token, { throughId: anchor });
    await request(inboxReadAll, 204, rateTenant.token, { throughId: anchor });
    const unreadAfterBulk = await request(
      '/notifications?unread=true',
      200,
      rateTenant.token,
    );
    assert.deepEqual(
      unreadAfterBulk.items.map((item) => item.id),
      [latest],
    );

    const rateRoute = '/conversations/' + rateConversation.id + '/messages';
    const rateBody = { body: 'Synthetic last allowed message' };
    const rateUrl = `${await app.getUrl()}/api/v1${rateRoute}`;
    const competing = await Promise.all(
      [randomUUID(), randomUUID()].map(async (key) => {
        const response = await fetch(rateUrl, {
          method: 'POST',
          headers: {
            Authorization: `Bearer ${rateTenant.token}`,
            'Content-Type': 'application/json',
            'Idempotency-Key': key,
          },
          body: JSON.stringify(rateBody),
          signal: AbortSignal.timeout(8000),
        });
        return { key, status: response.status, payload: await response.json() };
      }),
    );
    assert.deepEqual(
      competing.map((result) => result.status).sort(),
      [201, 429],
    );
    const { key: rateKey, payload: allowed } = competing.find(
      (result) => result.status === 201,
    );
    const rejected = competing.find((result) => result.status === 429);
    assert.equal(rejected.payload.error.code, 'RATE_LIMITED');
    assert.equal(
      (await request(rateRoute, 201, rateTenant.token, rateBody, rateKey)).id,
      allowed.id,
    );
    await request(
      rateRoute,
      201,
      lessor.token,
      { body: 'Synthetic participant reply' },
      randomUUID(),
    );

    let mobileFixtures;
    if (withMobile) {
      const first = await createAuthUser();
      const second = await createAuthUser();
      const owner = await createVerifiedLessor('mobile lessor');
      undo.unshift(() =>
        admin.from('properties').delete().eq('owner_id', owner.id),
      );
      const negotiationListing = randomUUID();
      checked(
        'Create synthetic negotiation listing',
        await admin.from('properties').insert({
          id: negotiationListing,
          owner_id: owner.id,
          title: 'Synthetic mobile negotiation listing',
          city: 'Amman',
          address_line: 'Synthetic street address',
          listing_purpose: 'rent',
          rental_price_monthly: 360,
          status: 'available',
        }),
      );
      // Revisions are retained by the API. Remove only this disposable fixture.
      undo.unshift(() =>
        localFixtureSql(`
          begin;
          delete from ajerni_internal.tenancy_activations where contract_id in (
            select id from public.contracts where property_id = '${negotiationListing}'
          );
          delete from public.contract_version_reviews where version_id in (
            select v.id from public.contract_versions v
            join public.contracts c on c.id = v.contract_id
            where c.property_id = '${negotiationListing}'
          );
          delete from public.contract_versions where contract_id in (
            select id from public.contracts where property_id = '${negotiationListing}'
          );
          delete from public.contracts where property_id = '${negotiationListing}';
          update public.rental_offers set status = 'cancelled', accepted_revision = null
            where property_id = '${negotiationListing}' and accepted_revision is not null;
          delete from public.offer_events
            where offer_id in (select id from public.rental_offers where property_id = '${negotiationListing}');
          delete from public.offer_revisions
            where offer_id in (select id from public.rental_offers where property_id = '${negotiationListing}');
          delete from public.rental_offers where property_id = '${negotiationListing}';
          commit;
        `),
      );
      undo.unshift(() =>
        admin
          .from('listing_messages')
          .delete()
          .eq('conversation_id', conversation.id),
      );
      mobileFixtures = {
        AJERNI_SMOKE_API: `${await app.getUrl()}/api/v1`,
        AJERNI_SMOKE_AUTH: origin,
        AJERNI_SMOKE_PUBLIC_KEY: config.SUPABASE_ANON_KEY,
        AJERNI_SMOKE_LISTING: propertyId,
        AJERNI_SMOKE_GALLERY_LISTING: alertListing,
        AJERNI_SMOKE_GALLERY_PHOTO: galleryPhoto,
        AJERNI_SMOKE_APPEALED_REPORT: report.id,
        AJERNI_SMOKE_REVIEWER_EMAIL: reviewer.email,
        AJERNI_SMOKE_REVIEWER_PASSWORD: reviewer.password,
        AJERNI_SMOKE_APPEAL_REVIEWER_EMAIL: appealReviewer.email,
        AJERNI_SMOKE_APPEAL_REVIEWER_PASSWORD: appealReviewer.password,
        AJERNI_SMOKE_FIRST_EMAIL: first.email,
        AJERNI_SMOKE_FIRST_PASSWORD: first.password,
        AJERNI_SMOKE_SECOND_EMAIL: second.email,
        AJERNI_SMOKE_SECOND_PASSWORD: second.password,
        AJERNI_SMOKE_OWNER_EMAIL: owner.email,
        AJERNI_SMOKE_OWNER_PASSWORD: owner.password,
        AJERNI_SMOKE_VIEWING_ID: viewing.id,
        AJERNI_SMOKE_VIEWING_EMAIL: tenant.email,
        AJERNI_SMOKE_VIEWING_PASSWORD: tenant.password,
        AJERNI_SMOKE_NEGOTIATION_LISTING: negotiationListing,
        AJERNI_SMOKE_CONVERSATION: conversation.id,
        AJERNI_SMOKE_CONTACT_EMAIL: lessor.email,
        AJERNI_SMOKE_CONTACT_PASSWORD: lessor.password,
      };
    }

    const contractId = randomUUID();
    checked(
      'Create synthetic active agreement',
      await admin.from('contracts').insert({
        id: contractId,
        property_id: propertyId,
        lessor_id: lessor.id,
        tenant_id: tenant.id,
        agreement_type: 'rent',
        total_agreed_price: 350,
        monthly_rent: 350.25,
        start_date: '2025-01-01',
        end_date: new Date(Date.now() + 3 * 86_400_000)
          .toISOString()
          .slice(0, 10),
        status: 'active',
      }),
    );
    undo.unshift(() => admin.from('contracts').delete().eq('id', contractId));

    const deniedExpiryDispatch = await tenant.client.rpc(
      'dispatch_lease_expiry_reminders',
    );
    assert.equal(deniedExpiryDispatch.error?.code, '42501');
    const expiryCounts = (
      await Promise.all([
        admin.rpc('dispatch_lease_expiry_reminders'),
        admin.rpc('dispatch_lease_expiry_reminders'),
      ])
    )
      .map((result) => checked('Dispatch lease expiry reminders', result))
      .sort();
    assert.deepEqual(expiryCounts, [0, 2]);
    for (const account of [tenant, lessor, rateTenant]) {
      const inbox = await request('/notifications', 200, account.token);
      assert.equal(
        inbox.items.filter(
          (item) =>
            item.kind === 'lease_expiry_reminder' &&
            item.resourceId === contractId,
        ).length,
        account === rateTenant ? 0 : 1,
      );
    }

    const leasePath = '/contracts/' + contractId;
    const originalLease = await request(leasePath, 200, tenant.token);
    assert.equal(originalLease.id, contractId);
    assert.equal(originalLease.lessorId, lessor.id);
    assert.equal(originalLease.tenantId, tenant.id);
    assert.deepEqual(await request(leasePath, 200, lessor.token), originalLease);

    // A conversation about this property grants no access to its agreement.
    await request(leasePath, 401);
    const hidden = await request(leasePath, 404, rateTenant.token);
    const missing = await request('/contracts/' + randomUUID(), 404, tenant.token);
    assert.equal(hidden.error.code, 'NOT_FOUND');
    assert.deepEqual(hidden, {
      error: { ...missing.error, requestId: hidden.error.requestId },
    });

    const renewalPath = leasePath + '/renewal';
    const futureDay = (days) =>
      new Date(Date.now() + days * 86_400_000).toISOString().slice(0, 10);
    const terms = {
      expectedEnd: originalLease.endsOn,
      startsOn: futureDay(4),
      endsOn: futureDay(32),
      monthlyRentJod: '355.129',
    };
    const renewalKey = randomUUID();
    const proposal = await request(
      renewalPath,
      201,
      tenant.token,
      terms,
      renewalKey,
    );
    assert.deepEqual(
      await request(renewalPath, 201, tenant.token, terms, renewalKey),
      proposal,
    );
    await request(renewalPath, 404, rateTenant.token);
    const counterpart = await request(renewalPath, 200, lessor.token);
    assert.equal(counterpart.canRespond, true);
    assert.deepEqual(
      [
        counterpart.proposal.id,
        counterpart.proposal.startsOn,
        counterpart.proposal.endsOn,
        counterpart.proposal.monthlyRentJod,
      ],
      [proposal.id, terms.startsOn, terms.endsOn, '355.129'],
    );
    const responsePath = renewalPath + '/' + proposal.id;
    const agree = { decision: 'agreed' };
    await request(responsePath, 403, tenant.token, agree, undefined, 'PUT');
    await Promise.all([
      request(responsePath, 204, lessor.token, agree, undefined, 'PUT'),
      request(responsePath, 204, lessor.token, agree, undefined, 'PUT'),
    ]);
    await request(
      responsePath,
      409,
      lessor.token,
      { decision: 'declined' },
      undefined,
      'PUT',
    );
    assert.equal(
      (await request(renewalPath, 200, tenant.token)).proposal.status,
      'agreed',
    );
    assert.deepEqual(
      await request(leasePath, 200, tenant.token),
      originalLease,
    );

    const rentedOwner = await createVerifiedLessor('rented listing owner');
    {
      const simulatedIdentityReviewer = await createAccount(
        'identity reviewer',
      );
      await localFixtureSql(`
      begin;
      update public.profiles set role = 'admin' where id = '${simulatedIdentityReviewer.id}';
      insert into ajerni_internal.identity_reviewers(profile_id) values ('${simulatedIdentityReviewer.id}');
      commit;
    `);
      undo.unshift(() =>
        localFixtureSql(
          `delete from ajerni_internal.identity_cases where actor_id = '${tenant.id}'`,
        ),
      );
      const identity = '/identity-checks';
      await request(identity + '/me', 401);
      assert.deepEqual(await request(identity + '/me', 200, tenant.token), {
        canReview: false,
        request: null,
      });
      const scenario = { scenario: 'sample_match' };
      const evidence = await request(
        identity + '/me',
        201,
        tenant.token,
        scenario,
      );
      assert.deepEqual(
        await request(identity + '/me', 201, tenant.token, scenario),
        evidence,
      );
      assert.equal(
        (await request(identity + '/me', 200, rateTenant.token)).request,
        null,
      );
      await request(identity + '/reviews', 403, rateTenant.token);
      const identityQueue = await request(
        identity + '/reviews',
        200,
        simulatedIdentityReviewer.token,
      );
      assert.deepEqual(identityQueue.items, [evidence]);
      const reviewPath = identity + '/reviews/' + evidence.id;
      const decision = { decision: 'demo_approved' };
      await request(
        reviewPath,
        403,
        rateTenant.token,
        decision,
        undefined,
        'PUT',
      );
      const reviewed = await request(
        reviewPath,
        200,
        simulatedIdentityReviewer.token,
        decision,
        undefined,
        'PUT',
      );
      assert.equal(reviewed.status, 'demo_approved');
      assert.deepEqual(
        (await request(identity + '/me', 200, tenant.token)).request,
        reviewed,
      );
      assert.equal(
        (await request('/profiles/me', 200, tenant.token)).is_verified,
        false,
      );
    }

    {
      const reviewer = await createAccount('ownership reviewer');
      const listing = randomUUID();
      await localFixtureSql(`
        begin;
        update public.profiles set role = 'admin' where id = '${reviewer.id}';
        insert into ajerni_internal.ownership_reviewers(profile_id) values ('${reviewer.id}');
        insert into public.properties(id, owner_id, title, city, address_line, listing_purpose, rental_price_monthly, status)
        values ('${listing}', '${rentedOwner.id}', 'Synthetic ownership request', 'Amman', 'Synthetic private address', 'rent', 350, 'draft');
        commit;
      `);
      undo.unshift(() =>
        localFixtureSql(
          `delete from public.properties where id = '${listing}'`,
        ),
      );
      const endpoint = '/ownership-checks/listings/' + listing;
      const queue = '/ownership-checks/reviews';
      const scenario = { scenario: 'sample_match' };
      await request(endpoint, 401);
      await request(endpoint, 404, tenant.token);
      await request(queue, 403, tenant.token);
      await request(endpoint, 400, rentedOwner.token, { scenario: 'invalid' });
      assert.deepEqual(await request(endpoint, 200, rentedOwner.token), {
        request: null,
      });
      const pending = await request(endpoint, 201, rentedOwner.token, scenario);
      assert.equal(pending.status, 'pending');
      assert.equal(pending.listingId, listing);
      assert.deepEqual(
        await request(endpoint, 201, rentedOwner.token, scenario),
        pending,
      );
      assert.ok(
        (await request(queue, 200, reviewer.token)).items.some(
          ({ id }) => id === pending.id,
        ),
      );
      const review = queue + '/' + pending.id;
      const approval = { decision: 'demo_approved' };
      const approved = await request(
        review,
        200,
        reviewer.token,
        approval,
        undefined,
        'PUT',
      );
      assert.deepEqual(
        await request(review, 200, reviewer.token, approval, undefined, 'PUT'),
        approved,
      );
      assert.deepEqual(await request(endpoint, 200, rentedOwner.token), {
        request: approved,
      });
      assert.equal(approved.status, 'demo_approved');
    }

    const rentedProperty = randomUUID();
    const acceptedOffer = randomUUID();
    const activeLease = randomUUID();
    await localFixtureSql(`
      begin;
      insert into public.properties(id,owner_id,title,city,address_line,listing_purpose,rental_price_monthly,status)
      values ('${rentedProperty}','${rentedOwner.id}','Synthetic reserved rental','Amman','Synthetic address','rent',350,'reserved');
      insert into public.rental_offers(id,property_id,bidder_id,lessor_id,offered_price,proposed_start_date)
      values ('${acceptedOffer}','${rentedProperty}','${tenant.id}','${rentedOwner.id}',350,current_date-3);
      insert into public.offer_revisions(offer_id,revision,proposer_id,monthly_rent,starts_on)
      values ('${acceptedOffer}',1,'${tenant.id}',350,current_date-3);
      update public.rental_offers set status='accepted',accepted_revision=1 where id='${acceptedOffer}';
      insert into public.contracts(id,property_id,lessor_id,tenant_id,offer_id,accepted_offer_revision,
        agreement_type,total_agreed_price,start_date,status)
      values ('${activeLease}','${rentedProperty}','${rentedOwner.id}','${tenant.id}','${acceptedOffer}',
        1,'rent',350,current_date-3,'active');
      insert into ajerni_internal.listing_discovery(property_id,neighborhood,latitude_e2,longitude_e2)
      values ('${rentedProperty}','Abdoun',3196,3592);
      commit;
    `);
    undo.unshift(() =>
      localFixtureSql(`
      begin;
      delete from public.contracts where id='${activeLease}';
      update public.rental_offers set status='cancelled',accepted_revision=null where id='${acceptedOffer}';
      delete from public.offer_revisions where offer_id='${acceptedOffer}';
      delete from public.rental_offers where id='${acceptedOffer}';
      delete from public.properties where id='${rentedProperty}';
      commit;
    `),
    );
    const ownerDetail = '/properties/mine/' + rentedProperty;
    const markRented = ownerDetail + '/mark-rented';
    await request(markRented, 404, tenant.token, undefined, undefined, 'POST');
    await Promise.all([
      request(markRented, 204, rentedOwner.token, undefined, undefined, 'POST'),
      request(markRented, 204, rentedOwner.token, undefined, undefined, 'POST'),
    ]);
    assert.equal(
      (await request(ownerDetail, 200, rentedOwner.token)).status,
      'rented',
    );
    await request('/properties/' + rentedProperty, 404);

    const charge = await request(
      '/rent-ledger',
      201,
      lessor.token,
      { contractId, dueOn: '2026-02-10' },
      randomUUID(),
    );
    undo.unshift(() => admin.from('rent_charges').delete().eq('id', charge.id));
    undo.unshift(() =>
      admin.from('rent_charge_events').delete().eq('charge_id', charge.id),
    );
    assert.deepEqual(charge.amount, { amount: '350.250', currency: 'JOD' });
    assert.equal(charge.mode, 'simulated');
    await request(
      '/rent-ledger',
      409,
      lessor.token,
      { contractId, dueOn: '2026-02-11' },
      randomUUID(),
    );
    const chargePath = `/rent-ledger/${charge.id}`;
    await request(chargePath, 404, reviewer.token);
    await request(
      `${chargePath}/reconcile`,
      409,
      lessor.token,
      undefined,
      randomUUID(),
      'POST',
    );
    const simulationKey = randomUUID();
    await Promise.all([
      request(
        `${chargePath}/simulate-payment`,
        200,
        tenant.token,
        undefined,
        simulationKey,
        'POST',
      ),
      request(
        `${chargePath}/simulate-payment`,
        200,
        tenant.token,
        undefined,
        simulationKey,
        'POST',
      ),
    ]);
    const reconciled = await request(
      `${chargePath}/reconcile`,
      200,
      lessor.token,
      undefined,
      randomUUID(),
      'POST',
    );
    assert.equal(reconciled.status, 'reconciled');
    assert.deepEqual(
      reconciled.events.map((event) => event.action),
      ['payment_simulated', 'reconciled'],
    );

    {
      const path = '/deposit-ledger/' + contractId;
      const recordDeposit = (status, actor, input, key = randomUUID()) =>
        request(path + '/events', status, actor, input, key, 'POST');
      undo.unshift(() =>
        localFixtureSql(
          "delete from ajerni_internal.simulated_deposit_events where contract_id='" +
            contractId +
            "';",
        ),
      );
      await request(path, 401);
      await request(path, 404, reviewer.token);
      const empty = await request(path, 200, lessor.token);
      assert.deepEqual(empty.actions, ['propose_hold']);

      const hold = { action: 'propose_hold', amountJod: '345.125' };
      const key = randomUUID();
      const heldProposals = await Promise.all([
        recordDeposit(200, lessor.token, hold, key),
        recordDeposit(200, lessor.token, hold, key),
      ]);
      const [proposal, replay] = heldProposals;
      assert.equal(proposal.latestEventId, replay.latestEventId);
      assert.equal(replay.events.length, 1);
      assert.equal(replay.amountJod, '345.125');

      const confirmation = {
        action: 'confirm_hold',
        expectedEventId: proposal.latestEventId,
      };
      await recordDeposit(404, lessor.token, confirmation);
      await recordDeposit(409, tenant.token, {
        ...confirmation,
        expectedEventId: null,
      });
      const held = await recordDeposit(200, tenant.token, confirmation);
      assert.equal(held.state, 'held');

      const returnTerms = {
        action: 'propose_settlement',
        expectedEventId: held.latestEventId,
        amountJod: '310.001',
      };
      await recordDeposit(400, lessor.token, returnTerms);
      const returnProposal = await recordDeposit(200, lessor.token, {
        ...returnTerms,
        note: 'Synthetic deduction',
      });
      await recordDeposit(400, tenant.token, {
        action: 'dispute_settlement',
        expectedEventId: returnProposal.latestEventId,
        note: ' ',
      });
      const disputed = await recordDeposit(200, tenant.token, {
        action: 'dispute_settlement',
        expectedEventId: returnProposal.latestEventId,
        note: 'Fixture parties disagree',
      });
      const fullReturn = await recordDeposit(200, lessor.token, {
        ...returnTerms,
        expectedEventId: disputed.latestEventId,
        amountJod: '345.125',
      });
      await recordDeposit(409, tenant.token, {
        action: 'confirm_settlement',
        expectedEventId: returnProposal.latestEventId,
      });
      const returned = await recordDeposit(200, tenant.token, {
        action: 'confirm_settlement',
        expectedEventId: fullReturn.latestEventId,
      });
      assert.equal(returned.returnJod, '345.125');
      assert.equal(returned.state, 'returned');
      assert.equal(returned.events.length, 6);
    }

    {
      const demo = await request(
        '/rent-ledger',
        201,
        lessor.token,
        {
          contractId,
          // The connected Flutter fixture creates its own March charge.
          dueOn: '2026-04-10',
        },
        randomUUID(),
      );
      undo.unshift(() => admin.from('rent_charges').delete().eq('id', demo.id));
      undo.unshift(() =>
        admin.from('rent_charge_events').delete().eq('charge_id', demo.id),
      );
      const endpoint = '/rent-ledger/' + demo.id;
      const action = endpoint + '/simulate-cliq';
      await request(action, 401, undefined, undefined, randomUUID(), 'POST');
      await request(
        action,
        404,
        reviewer.token,
        undefined,
        randomUUID(),
        'POST',
      );
      const key = randomUUID();
      const payment = await request(
        action,
        200,
        tenant.token,
        undefined,
        key,
        'POST',
      );
      assert.equal(payment.mode, 'simulated');
      assert.equal(payment.events[0].paymentMethod, 'cliq_demo');
      assert.deepEqual(
        await request(action, 200, tenant.token, undefined, key, 'POST'),
        payment,
      );
      await request(
        endpoint + '/simulate-payment',
        409,
        tenant.token,
        undefined,
        key,
        'POST',
      );
      const finalReceipt = await request(
        endpoint + '/reconcile',
        200,
        lessor.token,
        undefined,
        randomUUID(),
        'POST',
      );
      assert.equal(finalReceipt.status, 'reconciled');
      if (mobileFixtures) mobileFixtures.AJERNI_SMOKE_CLIQ_CHARGE = demo.id;
      assert.deepEqual(
        finalReceipt.events.map((event) => event.paymentMethod),
        ['cliq_demo', null],
      );
    }

    const maintenance = await request(
      '/maintenance',
      201,
      tenant.token,
      {
        contractId,
        title: 'Synthetic sink leak',
        description: 'Synthetic fixture detail',
        priority: 'routine',
      },
      randomUUID(),
    );
    undo.unshift(() =>
      admin.from('maintenance_requests').delete().eq('id', maintenance.id),
    );
    undo.unshift(() =>
      admin
        .from('maintenance_events')
        .delete()
        .eq('maintenance_id', maintenance.id),
    );
    assert.equal(maintenance.status, 'submitted');
    const maintenancePath = `/maintenance/${maintenance.id}`;
    {
      const endpoint = `${maintenancePath}/photos`;
      const source = sharp({
        create: { width: 2, height: 3, channels: 3, background: '#446688' },
      });
      const jpeg = await source
        .clone()
        .jpeg()
        .withMetadata({ orientation: 6 })
        .toBuffer();
      const input = {
        contentType: 'image/jpeg',
        image: jpeg.toString('base64'),
      };
      await request(endpoint, 401);
      await request(endpoint, 404, reviewer.token);
      await request(endpoint, 404, reviewer.token, input, randomUUID());
      await request(
        endpoint,
        400,
        tenant.token,
        { ...input, contentType: 'image/png' },
        randomUUID(),
      );
      await request(
        endpoint,
        400,
        tenant.token,
        {
          ...input,
          image: Buffer.alloc(512 * 1024 + 3).toString('base64'),
        },
        randomUUID(),
      );
      const key = randomUUID();
      const [first, repeated] = await Promise.all([
        request(endpoint, 201, tenant.token, input, key),
        request(endpoint, 201, tenant.token, input, key),
      ]);
      assert.equal(first.id, repeated.id);
      const png = await source.clone().png().toBuffer();
      const changed = {
        contentType: 'image/png',
        image: png.toString('base64'),
      };
      await request(endpoint, 409, tenant.token, changed, key);
      const second = await request(endpoint, 201, lessor.token, changed, key);
      const listing = await request(endpoint, 200, lessor.token);
      assert.deepEqual(
        listing.items.map((photo) => photo.id),
        [first.id, second.id],
      );
      const content = endpoint + '/' + first.id + '/content';
      await request(content, 404, reviewer.token);
      const response = await fetch((await app.getUrl()) + '/api/v1' + content, {
        headers: { Authorization: 'Bearer ' + lessor.token },
        signal: AbortSignal.timeout(8000),
      });
      assert.equal(response.status, 200);
      assert.equal(response.headers.get('cache-control'), 'no-store');
      assert.equal(response.headers.get('content-type'), 'image/webp');
      const bytes = Buffer.from(await response.arrayBuffer());
      verifyPhotoRestore('maintenance', first.id, bytes);
      const metadata = await sharp(bytes).metadata();
      assert.equal(metadata.format, 'webp');
      assert.equal(metadata.exif, undefined);
      assert.equal(metadata.width, 3);
      assert.equal(metadata.height, 2);
    }
    {
      const endpoint = `${maintenancePath}/assignment`;
      const assignment = { coordinator: 'tenant', expectedEventId: null };
      await request(endpoint, 401);
      await request(endpoint, 404, reviewer.token);
      await request(
        endpoint,
        404,
        tenant.token,
        assignment,
        randomUUID(),
        'PUT',
      );
      const key = randomUUID();
      const first = await request(
        endpoint,
        200,
        lessor.token,
        assignment,
        key,
        'PUT',
      );
      const repeat = await request(
        endpoint,
        200,
        lessor.token,
        assignment,
        key,
        'PUT',
      );
      assert.deepEqual(first, repeat);
      assert.equal(first.coordinator, 'tenant');
      assert.equal(first.events.length, 1);
      await request(
        endpoint,
        409,
        lessor.token,
        { coordinator: 'lessor' },
        randomUUID(),
        'PUT',
      );
      const cleared = await request(
        endpoint,
        200,
        lessor.token,
        {
          coordinator: 'unassigned',
          expectedEventId: first.latestEventId,
        },
        randomUUID(),
        'PUT',
      );
      assert.equal(cleared.coordinator, null);
      const history = await request(endpoint, 200, tenant.token);
      assert.equal(history.mayAssign, false);
      assert.deepEqual(
        history.events.map((event) => event.coordinator),
        [null, 'tenant'],
      );
    }
    const maintenanceStatusPath = `${maintenancePath}/status`;
    await request(maintenancePath, 404, reviewer.token);
    await request(
      maintenanceStatusPath,
      404,
      tenant.token,
      { status: 'acknowledged' },
      randomUUID(),
    );
    await request(
      maintenanceStatusPath,
      409,
      lessor.token,
      { status: 'completed' },
      randomUUID(),
    );
    const acknowledgmentKey = randomUUID();
    await Promise.all([
      request(
        maintenanceStatusPath,
        200,
        lessor.token,
        { status: 'acknowledged' },
        acknowledgmentKey,
      ),
      request(
        maintenanceStatusPath,
        200,
        lessor.token,
        { status: 'acknowledged' },
        acknowledgmentKey,
      ),
    ]);
    await request(
      maintenanceStatusPath,
      200,
      lessor.token,
      {
        status: 'scheduled',
        scheduledFor: new Date(Date.now() + 3600000).toISOString(),
      },
      randomUUID(),
    );
    await request(
      maintenanceStatusPath,
      200,
      lessor.token,
      { status: 'completed' },
      randomUUID(),
    );
    const ticket = await request(maintenancePath, 200, tenant.token);
    assert.deepEqual(
      ticket.events.map((event) => event.status),
      ['submitted', 'acknowledged', 'scheduled', 'completed'],
    );
    const updates = (
      await request('/notifications', 200, tenant.token)
    ).items.filter((item) => item.resourceId === maintenance.id);
    assert.equal(updates.length, 3);
    const inspection = await request(
      '/inspections',
      201,
      tenant.token,
      {
        contractId,
        type: 'check_in',
        findings: [{ room: 'Hall', item: 'Tile', condition: 'good' }],
      },
      randomUUID(),
    );
    undo.unshift(() =>
      admin.from('inspections').delete().eq('id', inspection.id),
    );
    undo.unshift(() =>
      admin
        .from('inspection_findings')
        .delete()
        .eq('inspection_id', inspection.id),
    );
    {
      const reviewPath = '/inspections/' + inspection.id + '/review';
      undo.unshift(() =>
        localFixtureSql(
          "delete from ajerni_internal.inspection_reviews where inspection_id='" +
            inspection.id +
            "';",
        ),
      );
      await request(reviewPath, 401);
      await request(reviewPath, 404, reviewer.token);
      assert.deepEqual(await request(reviewPath, 200, lessor.token), {
        mayRespond: true,
        response: null,
      });
      await request(
        reviewPath,
        404,
        tenant.token,
        { decision: 'acknowledged' },
        undefined,
        'PUT',
      );
      await request(
        reviewPath,
        400,
        lessor.token,
        { decision: 'disagreed' },
        undefined,
        'PUT',
      );
      const payload = {
        decision: 'disagreed',
        note: 'Synthetic review response',
      };
      const [first, second] = await Promise.all([
        request(reviewPath, 200, lessor.token, payload, undefined, 'PUT'),
        request(reviewPath, 200, lessor.token, payload, undefined, 'PUT'),
      ]);
      assert.deepEqual(first, second);
      assert.equal(first.mayRespond, false);
      assert.equal(first.response.decision, 'disagreed');
      assert.deepEqual(await request(reviewPath, 200, tenant.token), first);
      await request(
        reviewPath,
        409,
        lessor.token,
        { decision: 'acknowledged' },
        undefined,
        'PUT',
      );
    }
    {
      const history = '/contracts/' + contractId + '/property-history';
      await request(history, 401);
      await request(history, 404, reviewer.token);
      const beforeReview = await request(history, 200, tenant.token);
      assert.deepEqual(
        beforeReview.items.map(({ kind }) => kind),
        ['repair_completed'],
      );

      const checkout = await request(
        '/inspections',
        201,
        tenant.token,
        {
          contractId,
          type: 'check_out',
          findings: [{ room: 'Hall', item: 'Door', condition: 'good' }],
        },
        randomUUID(),
      );
      undo.unshift(() =>
        admin.from('inspections').delete().eq('id', checkout.id),
      );
      undo.unshift(() =>
        admin
          .from('inspection_findings')
          .delete()
          .eq('inspection_id', checkout.id),
      );
      undo.unshift(() =>
        localFixtureSql(
          "delete from ajerni_internal.inspection_reviews where inspection_id='" +
            checkout.id +
            "';",
        ),
      );
      await request(
        '/inspections/' + checkout.id + '/review',
        200,
        lessor.token,
        { decision: 'acknowledged' },
        undefined,
        'PUT',
      );
      const afterReview = await request(history, 200, tenant.token);
      assert.deepEqual(
        afterReview.items.map(({ kind }) => kind),
        ['check_out', 'repair_completed'],
      );
      assert.ok(
        afterReview.items.every(
          (event) =>
            Object.keys(event).length === 2 &&
            Number.isFinite(Date.parse(event.recordedAt)),
        ),
      );
      assert.deepEqual(await request(history, 200, lessor.token), afterReview);
    }
    const route = `/inspections/${inspection.id}/evidence-uploads`;
    const key = randomUUID();
    const contentType = 'image/png';
    const reserved = await request(
      route,
      201,
      tenant.token,
      { contentType },
      key,
    );
    undo.unshift(() =>
      admin.from('inspection_evidence_uploads').delete().eq('id', reserved.id),
    );
    assert.equal(reserved.bucket, 'inspection-evidence-quarantine');
    assert.equal(reserved.status, 'reserved');
    assert.deepEqual(
      await request(route, 201, tenant.token, { contentType }, key),
      reserved,
    );

    const inspectionImage = await sharp({
      create: {
        width: 48,
        height: 36,
        channels: 3,
        background: '#b99977',
      },
    })
      .png()
      .toBuffer();
    const wrongAccount = await lessor.client.storage
      .from(reserved.bucket)
      .upload(reserved.objectPath, pixel, { contentType });
    assert.ok(
      wrongAccount.error,
      'Another participant was able to upload to the reserved path',
    );
    checked(
      'Upload reserved bytes to local Storage',
      await tenant.client.storage
        .from(reserved.bucket)
        .upload(reserved.objectPath, inspectionImage, { contentType }),
    );
    undo.unshift(() =>
      admin.storage.from(reserved.bucket).remove([reserved.objectPath]),
    );
    const receipt = await request(`${route}/${reserved.id}`, 200, tenant.token);
    assert.equal(receipt.status, 'quarantined');
    const photos = '/inspections/' + inspection.id + '/photos';
    const finishPhoto = photos + '/' + reserved.id + '/finalize';
    const photoContent = photos + '/' + reserved.id + '/content';
    await request(photos, 401);
    await request(photos, 404, reviewer.token);
    assert.deepEqual((await request(photos, 200, lessor.token)).pending, []);
    assert.equal(
      (await request(photos, 200, tenant.token)).pending[0].id,
      reserved.id,
    );
    await request(finishPhoto, 404, lessor.token, undefined, undefined, 'PUT');
    await request(photoContent, 404, tenant.token);
    const finalized = await request(
      finishPhoto,
      200,
      tenant.token,
      undefined,
      undefined,
      'PUT',
    );
    assert.equal(finalized.status, 'processed');
    const repeated = await request(
      finishPhoto,
      200,
      tenant.token,
      undefined,
      undefined,
      'PUT',
    );
    assert.equal(repeated.status, 'processed');
    const viewed = await fetch(
      (await app.getUrl()) + '/api/v1' + photoContent,
      {
        headers: { Authorization: 'Bearer ' + lessor.token },
      },
    );
    assert.equal(viewed.status, 200);
    assert.equal(viewed.headers.get('cache-control'), 'no-store');
    const processed = Buffer.from(await viewed.arrayBuffer());
    verifyPhotoRestore('inspection', reserved.id, processed);
    await request(photoContent, 404, reviewer.token);
    const separator = reserved.objectPath.lastIndexOf('/');
    const remaining = checked(
      'Check that quarantine was cleaned',
      await admin.storage
        .from(reserved.bucket)
        .list(reserved.objectPath.slice(0, separator), {
          search: reserved.objectPath.slice(separator + 1),
        }),
    );
    assert.equal(
      remaining.length,
      0,
      'Raw inspection file survived finalization',
    );
    const webp = await sharp(processed).metadata();
    assert.equal(webp.format, 'webp');
    assert.equal(webp.exif, undefined);
    assert.deepEqual((await request(photos, 200, lessor.token)).items, [
      { id: reserved.id, position: 1 },
    ]);
    await request(`${route}/${reserved.id}`, 404, lessor.token);
    for (const account of [lessor, tenant]) {
      const download = await account.client.storage
        .from(reserved.bucket)
        .download(reserved.objectPath);
      assert.ok(
        download.error,
        'A participant was able to download quarantined bytes',
      );
    }
    if (mobileFixtures) {
      const emailAccount = `ajerni-code-${randomBytes(8).toString('hex')}@example.test`;
      undo.unshift(() =>
        localFixtureSql(
          `delete from auth.users where email='${emailAccount}';`,
        ),
      );
      undo.unshift(() =>
        admin
          .from('listing_reports')
          .delete()
          .eq('property_id', propertyId)
          .eq('reporter_id', tenant.id)
          .neq('id', report.id),
      );
      undo.unshift(() =>
        localFixtureSql(`
          begin;
          delete from public.maintenance_events where maintenance_id in (
            select id from public.maintenance_requests where contract_id='${contractId}' and id<>'${maintenance.id}'
          );
          delete from public.maintenance_requests where contract_id='${contractId}' and id<>'${maintenance.id}';
          delete from public.rent_charge_events where charge_id in (
            select id from public.rent_charges where contract_id='${contractId}' and id<>'${charge.id}'
          );
          delete from public.rent_charges where contract_id='${contractId}' and id<>'${charge.id}';
          delete from ajerni_internal.inspection_reviews where inspection_id in (
            select id from public.inspections where contract_id='${contractId}' and id<>'${inspection.id}'
          );
          delete from public.inspection_findings where inspection_id in (
            select id from public.inspections where contract_id='${contractId}' and id<>'${inspection.id}'
          );
          delete from public.inspections where contract_id='${contractId}' and id<>'${inspection.id}';
          commit;
        `),
      );
      await verifyMobileRepositories({
        ...mobileFixtures,
        AJERNI_SMOKE_ACTIVE_CONTRACT: contractId,
        AJERNI_SMOKE_CODE_EMAIL: emailAccount,
        AJERNI_SMOKE_MAIL: 'http://127.0.0.1:54324',
      });
    }
    console.log(
      'Local Auth, PostgREST, NestJS, RLS, viewing reminders, listing review and appeals, and private Storage checks passed.',
    );
  } finally {
    try {
      for (const remove of undo)
        checked('Clean up synthetic fixture', await remove());
    } finally {
      await app.close();
    }
  }
}
