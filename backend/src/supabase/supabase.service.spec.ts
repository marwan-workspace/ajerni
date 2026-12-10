import { ConfigService } from '@nestjs/config';
import { createClient } from '@supabase/supabase-js';
import { SupabaseService } from './supabase.service';

jest.mock('@supabase/supabase-js', () => ({ createClient: jest.fn() }));

describe('SupabaseService', () => {
  beforeEach(() => jest.mocked(createClient).mockReset());

  it('reuses a sessionless public client without sharing authenticated clients', async () => {
    const service = new SupabaseService(
      new ConfigService({
        SUPABASE_URL: 'https://example.supabase.co',
        SUPABASE_ANON_KEY: 'anon-key',
        SUPABASE_SERVICE_ROLE_KEY: 'service-key',
      }),
    );
    service.onModuleInit();
    const clients = [{}, {}, {}, {}] as ReturnType<typeof createClient>[];
    for (const client of clients)
      jest.mocked(createClient).mockReturnValueOnce(client);

    expect(service.getPublicClient()).toBe(clients[0]);
    expect(service.getUserClient('first-token')).toBe(clients[1]);
    expect(service.getUserClient('second-token')).toBe(clients[2]);
    expect(service.getAdminClient()).toBe(clients[3]);
    expect(service.getPublicClient()).toBe(clients[0]);
    expect(createClient).toHaveBeenCalledTimes(4);
    const [[, key, options]] = jest.mocked(createClient).mock.calls;
    expect(key).toBe('anon-key');
    expect(await options?.accessToken?.()).toBeNull();
  });

  it('creates a client with the authenticated user token', () => {
    const service = new SupabaseService(
      new ConfigService({
        SUPABASE_URL: 'https://example.supabase.co',
        SUPABASE_ANON_KEY: 'anon-key',
      }),
    );
    service.onModuleInit();
    const client = {} as ReturnType<typeof createClient>;
    jest.mocked(createClient).mockReturnValueOnce(client);

    expect(service.getUserClient('user-token')).toBe(client);
    expect(createClient).toHaveBeenCalledWith(
      'https://example.supabase.co',
      'anon-key',
      {
        auth: {
          persistSession: false,
          autoRefreshToken: false,
          detectSessionInUrl: false,
        },
        global: { headers: { Authorization: 'Bearer user-token' } },
      },
    );
  });
});
