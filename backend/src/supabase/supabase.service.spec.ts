import { ConfigService } from '@nestjs/config';
import { createClient } from '@supabase/supabase-js';
import { SupabaseService } from './supabase.service';

jest.mock('@supabase/supabase-js', () => ({ createClient: jest.fn() }));

describe('SupabaseService', () => {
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
