import { ConfigService } from '@nestjs/config';
import {
  FastifyAdapter,
  NestFastifyApplication,
} from '@nestjs/platform-fastify';
import { Test } from '@nestjs/testing';
import request from 'supertest';
import { AppModule } from '../src/app.module';
import { configureApp } from '../src/http/configure-app';

describe('Owner listing specifications API boundaries (#76)', () => {
  let app: NestFastifyApplication;
  let fetchSpy: jest.SpyInstance;

  const issuer = 'https://fixture.supabase.invalid/auth/v1';
  const readSpecsUrl =
    'https://fixture.supabase.invalid/rest/v1/rpc/read_owned_listing_specs';
  const setSpecsUrl =
    'https://fixture.supabase.invalid/rest/v1/rpc/set_owned_listing_specs';
  const searchUrl =
    'https://fixture.supabase.invalid/rest/v1/rpc/search_listing_cards_v2';

  const listingId = 'd1000000-0000-4000-8000-000000000001';
  const ownerId = 'e1000000-0000-4000-8000-000000000001';
  const outsiderId = 'e1000000-0000-4000-8000-000000000002';

  let ownerToken = '';
  let outsiderToken = '';

  const storedSpecs: {
    bedrooms: number | null;
    bathrooms: number | null;
    areaSqm: number | null;
    propertyType: string | null;
  } = {
    bedrooms: null,
    bathrooms: null,
    areaSqm: null,
    propertyType: null,
  };

  beforeAll(async () => {
    const { exportJWK, generateKeyPair, SignJWT } = await import('jose');
    const { privateKey, publicKey } = await generateKeyPair('ES256');
    const key = {
      ...(await exportJWK(publicKey)),
      kid: 'owner-specs-fixture-key',
      alg: 'ES256',
    };

    const signActor = (sub: string) =>
      new SignJWT({ role: 'authenticated' })
        .setProtectedHeader({ alg: 'ES256', kid: key.kid })
        .setIssuer(issuer)
        .setAudience('authenticated')
        .setSubject(sub)
        .setExpirationTime('5m')
        .sign(privateKey);

    ownerToken = await signActor(ownerId);
    outsiderToken = await signActor(outsiderId);

    fetchSpy = jest
      .spyOn(global, 'fetch')
      .mockImplementation(async (input, init) => {
        const url =
          typeof input === 'string'
            ? input
            : input instanceof URL
              ? input.href
              : input.url;
        if (url === `${issuer}/.well-known/jwks.json`) {
          return Response.json({ keys: [key] });
        }
        const headers = new Headers(init?.headers);
        const authorization = headers.get('authorization');
        const body = JSON.parse(
          typeof init?.body === 'string' ? init.body : '{}',
        ) as Record<string, unknown>;

        if (url === readSpecsUrl) {
          if (authorization !== `Bearer ${ownerToken}` || body.p_id !== listingId) {
            return Response.json(
              { code: 'P0002', message: 'Listing not found' },
              { status: 404 },
            );
          }
          return Response.json({ ...storedSpecs });
        }

        if (url === setSpecsUrl) {
          if (authorization !== `Bearer ${ownerToken}` || body.p_id !== listingId) {
            return Response.json(
              { code: 'P0002', message: 'Listing not found' },
              { status: 404 },
            );
          }
          storedSpecs.bedrooms = (body.p_bedrooms as number | null) ?? null;
          storedSpecs.bathrooms = (body.p_bathrooms as number | null) ?? null;
          storedSpecs.areaSqm = (body.p_area_sqm as number | null) ?? null;
          storedSpecs.propertyType = (body.p_property_type as string | null) ?? null;
          return new Response(null, { status: 204 });
        }

        if (url === searchUrl) {
          const minBedrooms = body.p_min_bedrooms as number | null;
          const propertyType = body.p_property_type as string | null;
          const matches =
            (minBedrooms == null ||
              (storedSpecs.bedrooms != null && storedSpecs.bedrooms >= minBedrooms)) &&
            (propertyType == null || storedSpecs.propertyType === propertyType);
          return Response.json(
            matches
              ? [
                  {
                    id: listingId,
                    title: 'Khalda Residence',
                    description: 'Sunny home',
                    city: 'Amman',
                    listing_purpose: 'rent',
                    rental_price_monthly: 420,
                    sale_price: null,
                    neighborhood: 'Khalda',
                    amenities: ['parking'],
                    latitude_e2: 3198,
                    longitude_e2: 3586,
                    cover_photo_id: null,
                    bedrooms: storedSpecs.bedrooms,
                    bathrooms: storedSpecs.bathrooms,
                    area_sqm: storedSpecs.areaSqm,
                    property_type: storedSpecs.propertyType,
                  },
                ]
              : [],
          );
        }

        return Response.json({ message: 'unexpected url' }, { status: 500 });
      });

    const configValues: Record<string, string> = {
      NODE_ENV: 'test',
      AJERNI_ENV: 'development',
      SUPABASE_URL: 'https://fixture.supabase.invalid',
      SUPABASE_ANON_KEY: 'fixture-anon-key',
    };
    const moduleRef = await Test.createTestingModule({
      imports: [AppModule],
    })
      .overrideProvider(ConfigService)
      .useValue({
        get: (k: string) => configValues[k],
        getOrThrow: (k: string) => {
          const value = configValues[k];
          if (value === undefined) throw new Error(`Missing config ${k}`);
          return value;
        },
      })
      .compile();

    app = moduleRef.createNestApplication<NestFastifyApplication>(
      new FastifyAdapter(),
    );
    configureApp(app);
    await app.init();
    await app.getHttpAdapter().getInstance().ready();
  });

  afterAll(async () => {
    fetchSpy.mockRestore();
    await app.close();
  });

  it('preserves null specs on existing listings, persists owner edits into public details & search, and allows clearing', async () => {
    // 1. Legacy listing starts with all-null specs
    const initial = await request(app.getHttpServer())
      .get(`/api/v1/properties/mine/${listingId}/specs`)
      .set('Authorization', `Bearer ${ownerToken}`)
      .expect(200);
    expect(initial.headers['cache-control']).toContain('no-store');
    expect(initial.body).toEqual({
      bedrooms: null,
      bathrooms: null,
      areaSqm: null,
      propertyType: null,
    });

    // 2. Owner saves valid specs
    await request(app.getHttpServer())
      .put(`/api/v1/properties/mine/${listingId}/specs`)
      .set('Authorization', `Bearer ${ownerToken}`)
      .send({
        bedrooms: 3,
        bathrooms: 2,
        areaSqm: 145,
        propertyType: 'apartment',
      })
      .expect(204);

    // 3. Owner reads back updated specs
    const saved = await request(app.getHttpServer())
      .get(`/api/v1/properties/mine/${listingId}/specs`)
      .set('Authorization', `Bearer ${ownerToken}`)
      .expect(200);
    expect(saved.body).toEqual({
      bedrooms: 3,
      bathrooms: 2,
      areaSqm: 145,
      propertyType: 'apartment',
    });

    // 4. Persisted specs appear in public detail & match public search
    const detail = await request(app.getHttpServer())
      .get(`/api/v1/properties/${listingId}`)
      .expect(200);
    expect(detail.body).toMatchObject({
      id: listingId,
      bedrooms: 3,
      bathrooms: 2,
      areaSqm: 145,
      propertyType: 'apartment',
    });

    const matched = await request(app.getHttpServer())
      .get('/api/v1/properties?minBedrooms=3&propertyType=apartment')
      .expect(200);
    expect(matched.body.items).toHaveLength(1);

    // 5. Editing existing listing updates and clears fields cleanly
    await request(app.getHttpServer())
      .put(`/api/v1/properties/mine/${listingId}/specs`)
      .set('Authorization', `Bearer ${ownerToken}`)
      .send({
        bedrooms: 4,
        bathrooms: null,
        areaSqm: 180,
        propertyType: 'duplex',
      })
      .expect(204);

    const edited = await request(app.getHttpServer())
      .get(`/api/v1/properties/mine/${listingId}/specs`)
      .set('Authorization', `Bearer ${ownerToken}`)
      .expect(200);
    expect(edited.body).toEqual({
      bedrooms: 4,
      bathrooms: null,
      areaSqm: 180,
      propertyType: 'duplex',
    });
  });

  it('denies unrelated authenticated users on both GET and PUT without mutating state', async () => {
    await request(app.getHttpServer())
      .get(`/api/v1/properties/mine/${listingId}/specs`)
      .set('Authorization', `Bearer ${outsiderToken}`)
      .expect(404);

    await request(app.getHttpServer())
      .put(`/api/v1/properties/mine/${listingId}/specs`)
      .set('Authorization', `Bearer ${outsiderToken}`)
      .send({
        bedrooms: 1,
        bathrooms: 1,
        areaSqm: 50,
        propertyType: 'studio',
      })
      .expect(404);

    // Confirm owner's saved specs were not mutated by outsider
    const verify = await request(app.getHttpServer())
      .get(`/api/v1/properties/mine/${listingId}/specs`)
      .set('Authorization', `Bearer ${ownerToken}`)
      .expect(200);
    expect(verify.body.propertyType).toBe('duplex');
    expect(verify.body.bedrooms).toBe(4);
  });

  it('rejects invalid specification values with 400 Bad Request', async () => {
    for (const invalidBody of [
      { bedrooms: -1 },
      { bedrooms: 21 },
      { bedrooms: 1.5 },
      { bathrooms: -1 },
      { areaSqm: 9 },
      { areaSqm: 10001 },
      { propertyType: 'castle' },
    ]) {
      await request(app.getHttpServer())
        .put(`/api/v1/properties/mine/${listingId}/specs`)
        .set('Authorization', `Bearer ${ownerToken}`)
        .send(invalidBody)
        .expect(400);
    }
  });
});
