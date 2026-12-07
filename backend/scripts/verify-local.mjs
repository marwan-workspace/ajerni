import assert from 'node:assert/strict';
import { randomBytes, randomUUID } from 'node:crypto';
import { createRequire } from 'node:module';
import { NestFactory } from '@nestjs/core';
import { FastifyAdapter } from '@nestjs/platform-fastify';
import { createClient } from '@supabase/supabase-js';

const pixel = Buffer.from(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jP1sAAAAASUVORK5CYII=',
  'base64',
);

function checked(label, result) {
  if (result.error) throw new Error(`${label}: ${result.error.message}`);
  return result.data;
}

export async function verifyLocalServices(config) {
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
    });
    const payload = await response.json();
    assert.equal(
      response.status,
      status,
      `${path}: ${response.status} ${JSON.stringify(payload)}`,
    );
    return payload;
  }

  async function createAccount(role) {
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
    const client = createClient(origin, config.SUPABASE_ANON_KEY, options);
    const { session } = checked(
      'Sign in to local Auth',
      await client.auth.signInWithPassword({ email, password }),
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
    return { id: user.id, token, client };
  }

  try {
    await app.listen(0, '127.0.0.1');
    assert.equal((await request('/health', 200)).status, 'ok');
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
        start_date: '2025-01-01',
        status: 'active',
      }),
    );
    undo.unshift(() => admin.from('contracts').delete().eq('id', contractId));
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
        .upload(reserved.objectPath, pixel, { contentType }),
    );
    undo.unshift(() =>
      admin.storage.from(reserved.bucket).remove([reserved.objectPath]),
    );
    const receipt = await request(`${route}/${reserved.id}`, 200, tenant.token);
    assert.equal(receipt.status, 'quarantined');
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
    console.log(
      'Local Auth, PostgREST, NestJS, RLS and private Storage checks passed.',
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
