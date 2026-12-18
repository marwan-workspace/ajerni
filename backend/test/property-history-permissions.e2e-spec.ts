import { ConfigService } from '@nestjs/config';
import {
  FastifyAdapter,
  NestFastifyApplication,
} from '@nestjs/platform-fastify';
import { Test } from '@nestjs/testing';
import request from 'supertest';
import { AppModule } from '../src/app.module';
import { configureApp } from '../src/http/configure-app';

describe('Property History authenticated role and redaction boundaries (#80)', () => {
  let app: NestFastifyApplication;
  let fetchSpy: jest.SpyInstance;

  const issuer = 'https://fixture.supabase.invalid/auth/v1';
  const rpcUrl =
    'https://fixture.supabase.invalid/rest/v1/rpc/read_tenancy_property_history';
  const activeLeaseId = 'a1000000-0000-4000-8000-000000000001';
  const draftLeaseId = 'a1000000-0000-4000-8000-000000000002';
  const forbiddenLeaseId = 'a1000000-0000-4000-8000-000000000003';
  const malformedLeaseId = 'a1000000-0000-4000-8000-000000000004';

  const actors = {
    lessor: 'b2000000-0000-4000-8000-000000000001',
    tenant: 'b2000000-0000-4000-8000-000000000002',
    outsider: 'b2000000-0000-4000-8000-000000000003',
    staff: 'b2000000-0000-4000-8000-000000000004',
  } as const;

  const tokens: Record<keyof typeof actors, string> = {
    lessor: '',
    tenant: '',
    outsider: '',
    staff: '',
  };
  const rpcCalls: Array<{
    authorization: string | null;
    apikey: string | null;
    body: unknown;
  }> = [];

  beforeAll(async () => {
    const { exportJWK, generateKeyPair, SignJWT } = await import('jose');
    const { privateKey, publicKey } = await generateKeyPair('ES256');
    const key = {
      ...(await exportJWK(publicKey)),
      kid: 'property-history-fixture-key',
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

    tokens.lessor = await signActor(actors.lessor);
    tokens.tenant = await signActor(actors.tenant);
    tokens.outsider = await signActor(actors.outsider);
    tokens.staff = await signActor(actors.staff);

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
        if (url === rpcUrl) {
          const headers = new Headers(init?.headers);
          const authorization = headers.get('authorization');
          const apikey = headers.get('apikey');
          const body = JSON.parse(
            typeof init?.body === 'string' ? init.body : '{}',
          ) as {
            p_contract?: string;
          };
          rpcCalls.push({ authorization, apikey, body });

          const isParticipant =
            authorization === `Bearer ${tokens.lessor}` ||
            authorization === `Bearer ${tokens.tenant}`;

          if (body.p_contract === forbiddenLeaseId) {
            return Response.json(
              { code: '42501', message: 'permission denied' },
              { status: 403 },
            );
          }
          if (body.p_contract === malformedLeaseId && isParticipant) {
            return Response.json({
              items: [
                {
                  kind: 'disagreed',
                  recordedAt: '2026-12-10T10:00:00.000Z',
                  note: 'Private disagreement text',
                },
              ],
            });
          }
          if (body.p_contract === activeLeaseId && isParticipant) {
            return Response.json({
              contractId: activeLeaseId,
              lessorId: actors.lessor,
              tenantId: actors.tenant,
              items: [
                {
                  kind: 'check_out',
                  recordedAt: '2026-12-10T10:00:00.000Z',
                  summaryNotes: 'Private handover note',
                  inspectorId: actors.lessor,
                },
                {
                  kind: 'repair_completed',
                  recordedAt: '2026-12-09T08:30:00.000Z',
                  actorId: actors.lessor,
                  note: 'Private repair cost note',
                },
              ],
            });
          }
          // Unrelated users, non-participant staff, and draft leases all receive P0002.
          return Response.json(
            { code: 'P0002', message: 'Tenancy not found' },
            { status: 400 },
          );
        }
        throw new Error(`Unexpected outbound request in fixture: ${url}`);
      });

    const fixture = await Test.createTestingModule({ imports: [AppModule] })
      .overrideProvider(ConfigService)
      .useValue(
        new ConfigService({
          SUPABASE_URL: 'https://fixture.supabase.invalid/',
          SUPABASE_ANON_KEY: 'public-fixture',
        }),
      )
      .compile();

    app = fixture.createNestApplication<NestFastifyApplication>(
      new FastifyAdapter(),
    );
    configureApp(app);
    await app.init();
    await app.getHttpAdapter().getInstance().ready();
  });

  beforeEach(() => {
    rpcCalls.length = 0;
  });

  afterAll(async () => {
    await app.close();
    fetchSpy.mockRestore();
  });

  it('rejects unauthenticated and malformed contract requests before invoking RPC', async () => {
    const unauth = await request(app.getHttpServer())
      .get(`/api/v1/contracts/${activeLeaseId}/property-history`)
      .expect(401)
      .expect('www-authenticate', 'Bearer');
    expect(unauth.body).toEqual({
      error: {
        code: 'AUTHENTICATION_REQUIRED',
        message: 'Sign in with a valid session',
        requestId: expect.any(String),
      },
    });

    const invalid = await request(app.getHttpServer())
      .get('/api/v1/contracts/not-a-uuid/property-history')
      .set('Authorization', `Bearer ${tokens.tenant}`)
      .expect(400);
    expect(invalid.body).toEqual({
      error: {
        code: 'INVALID_REQUEST',
        message: 'The request contains invalid data',
        requestId: expect.any(String),
      },
    });
    expect(rpcCalls).toHaveLength(0);
  });

  it.each(['lessor', 'tenant'] as const)(
    'returns redacted tenancy timeline with no-store for authorized %s',
    async (role) => {
      const response = await request(app.getHttpServer())
        .get(`/api/v1/contracts/${activeLeaseId}/property-history`)
        .set('Authorization', `Bearer ${tokens[role]}`)
        .expect(200)
        .expect('cache-control', 'no-store');

      expect(response.body).toEqual({
        items: [
          { kind: 'check_out', recordedAt: '2026-12-10T10:00:00.000Z' },
          { kind: 'repair_completed', recordedAt: '2026-12-09T08:30:00.000Z' },
        ],
      });
      expect(response.text).not.toContain('Private handover note');
      expect(response.text).not.toContain('Private repair cost note');
      expect(response.text).not.toContain(actors.lessor);
      expect(response.text).not.toContain(actors.tenant);
      expect(rpcCalls).toEqual([
        {
          authorization: `Bearer ${tokens[role]}`,
          apikey: 'public-fixture',
          body: { p_contract: activeLeaseId },
        },
      ]);
    },
  );

  it.each([
    ['unrelated tenant', 'outsider', activeLeaseId],
    ['non-participant staff reviewer', 'staff', activeLeaseId],
    ['participant on draft lease', 'tenant', draftLeaseId],
  ] as const)(
    'returns 404 without leaking tenancy existence for %s',
    async (_label, role, leaseId) => {
      const response = await request(app.getHttpServer())
        .get(`/api/v1/contracts/${leaseId}/property-history`)
        .set('Authorization', `Bearer ${tokens[role]}`)
        .expect(404);

      expect(response.body).toEqual({
        error: {
          code: 'NOT_FOUND',
          message: 'The requested resource was not found',
          requestId: expect.any(String),
        },
      });
      expect(response.text).not.toContain('Tenancy not found');
      expect(rpcCalls).toEqual([
        {
          authorization: `Bearer ${tokens[role]}`,
          apikey: 'public-fixture',
          body: { p_contract: leaseId },
        },
      ]);
    },
  );

  it('maps 42501 privilege denials to 403 and fails closed on unallowlisted payloads', async () => {
    const forbidden = await request(app.getHttpServer())
      .get(`/api/v1/contracts/${forbiddenLeaseId}/property-history`)
      .set('Authorization', `Bearer ${tokens.staff}`)
      .expect(403);
    expect(forbidden.body).toEqual({
      error: {
        code: 'FORBIDDEN',
        message: 'This action is not permitted',
        requestId: expect.any(String),
      },
    });

    const malformed = await request(app.getHttpServer())
      .get(`/api/v1/contracts/${malformedLeaseId}/property-history`)
      .set('Authorization', `Bearer ${tokens.tenant}`)
      .expect(503);
    expect(malformed.body).toEqual({
      error: {
        code: 'SERVICE_UNAVAILABLE',
        message: 'The service is temporarily unavailable',
        requestId: expect.any(String),
      },
    });
    expect(malformed.text).not.toContain('Private disagreement text');
  });
});
