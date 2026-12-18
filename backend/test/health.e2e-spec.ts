import { Test } from '@nestjs/testing';
import {
  FastifyAdapter,
  NestFastifyApplication,
} from '@nestjs/platform-fastify';
import request from 'supertest';
import { HealthController } from '../src/health/health.controller';
import { configureApp } from '../src/http/configure-app';
import { SupabaseService } from '../src/supabase/supabase.service';

describe('Health probes', () => {
  let app: NestFastifyApplication;
  const probe = jest.fn();
  const limit = jest.fn().mockReturnValue({ abortSignal: probe });
  const select = jest.fn().mockReturnValue({ limit });
  const from = jest.fn().mockReturnValue({ select });
  const endpoint = '/api/v1/health/ready';

  beforeEach(async () => {
    jest.clearAllMocks();
    const fixture = await Test.createTestingModule({
      controllers: [HealthController],
      providers: [
        {
          provide: SupabaseService,
          useValue: { getPublicClient: () => ({ from }) },
        },
      ],
    }).compile();
    app = fixture.createNestApplication<NestFastifyApplication>(
      new FastifyAdapter(),
    );
    configureApp(app);
    await app.init();
    await app.getHttpAdapter().getInstance().ready();
  });
  afterEach(async () => {
    await app.close();
  });

  it('keeps liveness independent of the data API', async () => {
    const result = await request(app.getHttpServer())
      .get('/api/v1/health')
      .expect(200);
    expect(result.body).toEqual({
      service: 'ajerni-api',
      status: 'ok',
      timestamp: expect.any(String),
    });
    expect(probe).not.toHaveBeenCalled();
  });

  it('coalesces probes, accepts an empty catalog and exposes only status', async () => {
    probe.mockResolvedValueOnce({ error: null, status: 200, data: null });
    await Promise.all(
      Array.from({ length: 3 }, () =>
        request(app.getHttpServer())
          .get(endpoint)
          .expect(200)
          .expect('cache-control', 'no-store')
          .expect({ status: 'ready' }),
      ),
    );
    expect(from).toHaveBeenCalledWith('properties');
    expect(select).toHaveBeenCalledWith('id', { head: true });
    expect(limit).toHaveBeenCalledWith(1);
    expect(probe).toHaveBeenCalledTimes(1);
  });

  it('shares one unresolved probe between simultaneous callers', async () => {
    const health = app.get(HealthController);
    let finish!: () => void;
    probe.mockImplementationOnce(
      () =>
        new Promise((resolve) => {
          finish = () => resolve({ error: null, status: 206 });
        }),
    );
    const first = health.ready();
    const second = health.ready();
    finish();
    await expect(Promise.all([first, second])).resolves.toEqual([
      { status: 'ready' },
      { status: 'ready' },
    ]);
    expect(probe).toHaveBeenCalledTimes(1);
  });

  it('expires both outage and success results without masking recovery', async () => {
    const clock = jest.spyOn(performance, 'now').mockReturnValue(100);
    try {
      probe
        .mockResolvedValueOnce({ error: {}, status: 503 })
        .mockResolvedValueOnce({ error: null, status: 200 })
        .mockRejectedValueOnce(new Error('offline'));
      const check = (status: number) =>
        request(app.getHttpServer()).get(endpoint).expect(status);
      await check(503);
      clock.mockReturnValue(2099);
      await check(503);
      expect(probe).toHaveBeenCalledTimes(1);
      clock.mockReturnValue(2100);
      await check(200);
      clock.mockReturnValue(4099);
      await check(200);
      expect(probe).toHaveBeenCalledTimes(2);
      clock.mockReturnValue(4100);
      await check(503);
      expect(probe).toHaveBeenCalledTimes(3);
    } finally {
      clock.mockRestore();
    }
  });

  it.each(['query', 'transport', 'timeout'])(
    'returns a private 503 on %s failure',
    async (mode) => {
      const sensitive = 'internal synthetic detail';
      if (mode === 'transport')
        probe.mockRejectedValueOnce(new Error(sensitive));
      else if (mode === 'query')
        probe.mockResolvedValueOnce({
          error: { message: sensitive },
          status: 403,
        });
      else probe.mockImplementationOnce(() => new Promise(() => {}));
      const result = await request(app.getHttpServer())
        .get(endpoint)
        .timeout(3000)
        .expect(503)
        .expect('cache-control', 'no-store');
      expect(result.body).toEqual({
        error: {
          code: 'SERVICE_UNAVAILABLE',
          message: 'The service is temporarily unavailable',
          requestId: expect.any(String),
        },
      });
      expect(result.text).not.toContain(sensitive);
      if (mode === 'timeout') expect(probe.mock.calls[0][0].aborted).toBe(true);
    },
  );
});
