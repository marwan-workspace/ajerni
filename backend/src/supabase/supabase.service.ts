import { Injectable, OnModuleInit } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { createClient, SupabaseClient } from '@supabase/supabase-js';
import { getSupabaseOrigin } from './supabase-origin';

@Injectable()
export class SupabaseService implements OnModuleInit {
  private supabaseUrl!: string;
  private anonKey!: string;
  private serviceRoleKey!: string;
  private publicClient?: SupabaseClient;

  constructor(private readonly config: ConfigService) {}

  onModuleInit() {
    this.supabaseUrl = getSupabaseOrigin(this.config);
    this.anonKey = this.config.get<string>('SUPABASE_ANON_KEY') ?? '';
    this.serviceRoleKey =
      this.config.get<string>('SUPABASE_SERVICE_ROLE_KEY') ?? '';

    if (!this.anonKey || this.anonKey.includes('your-supabase')) {
      throw new Error(
        'Missing or placeholder SUPABASE_ANON_KEY in backend/.env',
      );
    }
  }

  getPublicClient(): SupabaseClient {
    // A token provider disables the SDK's mutable auth session for public reads.
    return (this.publicClient ??= createClient(this.supabaseUrl, this.anonKey, {
      accessToken: async () => null,
    }));
  }

  getUserClient(accessToken: string): SupabaseClient {
    return createClient(this.supabaseUrl, this.anonKey, {
      auth: {
        persistSession: false,
        autoRefreshToken: false,
        detectSessionInUrl: false,
      },
      global: {
        headers: { Authorization: `Bearer ${accessToken}` },
      },
    });
  }

  getAdminClient(): SupabaseClient {
    if (!this.serviceRoleKey) {
      throw new Error('SUPABASE_SERVICE_ROLE_KEY is not configured');
    }
    return createClient(this.supabaseUrl, this.serviceRoleKey, {
      auth: {
        persistSession: false,
        autoRefreshToken: false,
        detectSessionInUrl: false,
      },
    });
  }
}
