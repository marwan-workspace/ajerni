import { ConfigService } from '@nestjs/config';
import {
  FastifyAdapter,
  NestFastifyApplication,
} from '@nestjs/platform-fastify';
import { Test } from '@nestjs/testing';
import { AppModule } from '../src/app.module';
import { configureApp, createOpenApi } from '../src/http/configure-app';
import { SupabaseService } from '../src/supabase/supabase.service';

// A missing decorator must not silently move a private route outside the audit.
const publicHandlers = new Set([
  'HealthController_check',
  'HealthController_ready',
  'PropertiesController_list',
  'PropertiesController_find',
  'PublicListingGalleryController_list',
  'PublicListingGalleryController_photo',
  'SimulatedDocumentVerificationController_verify',
]);

it('documents JSON errors and challenges all private operations', async () => {
  const fixture = await Test.createTestingModule({ imports: [AppModule] })
    .overrideProvider(ConfigService)
    .useValue(
      new ConfigService({ SUPABASE_URL: 'https://fixture.supabase.invalid/' }),
    )
    .overrideProvider(SupabaseService)
    .useValue(Object.freeze({}))
    .compile();
  const app = fixture.createNestApplication<NestFastifyApplication>(
    new FastifyAdapter(),
  );
  try {
    configureApp(app);
    const { paths } = createOpenApi(app);
    await app.init();
    const seen = new Set<string>();
    for (const [path, operations] of Object.entries(paths)) {
      for (const method of ['get', 'post', 'put', 'patch', 'delete'] as const) {
        const operation = operations[method];
        if (!operation) continue;
        const id = operation.operationId;
        if (!id || seen.has(id))
          throw new Error('Missing or duplicate operation ID at ' + path);
        seen.add(id);
        for (const [status, response] of Object.entries(operation.responses)) {
          if (!/^[45]/.test(status)) continue;
          expect({ id, status, response }).toMatchObject({
            id,
            status,
            response: {
              content: {
                'application/json': {
                  schema: { $ref: '#/components/schemas/ApiErrorResponse' },
                },
              },
            },
          });
        }
        if (publicHandlers.has(id)) {
          expect(operation.security ?? []).toEqual([]);
          continue;
        }
        expect({ id, auth: operation.security }).toEqual({
          id,
          auth: [{ bearer: [] }],
        });
        expect(operation.responses['401']).toBeDefined();
        const response = await app.inject({
          method,
          url: path.replace(
            /\{[^}]+\}/g,
            '12345678-1234-4234-8234-123456789abc',
          ),
        });
        expect({
          id,
          status: response.statusCode,
          challenge: response.headers['www-authenticate'],
        }).toEqual({ id, status: 401, challenge: 'Bearer' });
        expect(response.json()).toEqual({
          error: {
            code: 'AUTHENTICATION_REQUIRED',
            message: 'Sign in with a valid session',
            requestId: expect.any(String),
          },
        });
      }
    }
    for (const id of publicHandlers) expect(seen.has(id)).toBe(true);
    expect(seen.size - publicHandlers.size).toBeGreaterThanOrEqual(124);
  } finally {
    await app.close();
  }
});

it('rejects malformed or invalid bearer tokens across all private operations', async () => {
  const fixture = await Test.createTestingModule({ imports: [AppModule] })
    .overrideProvider(ConfigService)
    .useValue(
      new ConfigService({ SUPABASE_URL: 'https://fixture.supabase.invalid/' }),
    )
    .overrideProvider(SupabaseService)
    .useValue(Object.freeze({}))
    .compile();
  const app = fixture.createNestApplication<NestFastifyApplication>(
    new FastifyAdapter(),
  );
  try {
    configureApp(app);
    const { paths } = createOpenApi(app);
    await app.init();
    let checked = 0;
    for (const [path, operations] of Object.entries(paths)) {
      for (const method of ['get', 'post', 'put', 'patch', 'delete'] as const) {
        const operation = operations[method];
        if (!operation || publicHandlers.has(operation.operationId ?? '')) {
          continue;
        }
        const response = await app.inject({
          method,
          url: path.replace(
            /\{[^}]+\}/g,
            '12345678-1234-4234-8234-123456789abc',
          ),
          headers: { authorization: 'Bearer invalid.jwt.token' },
        });
        expect({
          id: operation.operationId,
          status: response.statusCode,
          challenge: response.headers['www-authenticate'],
        }).toEqual({
          id: operation.operationId,
          status: 401,
          challenge: 'Bearer',
        });
        expect(response.json()).toEqual({
          error: {
            code: 'AUTHENTICATION_REQUIRED',
            message: 'Sign in with a valid session',
            requestId: expect.any(String),
          },
        });
        checked++;
      }
    }
    expect(checked).toBeGreaterThanOrEqual(124);
  } finally {
    await app.close();
  }
});
