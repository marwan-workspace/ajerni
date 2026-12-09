import { Injectable, NotFoundException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { throwDataApiError } from '../supabase/data-api-error';
import {
  getSupabaseOrigin,
  LOCAL_SUPABASE_ORIGIN,
} from '../supabase/supabase-origin';
import { SupabaseService } from '../supabase/supabase.service';
import type {
  DecideDemoIdentityDto,
  DemoIdentityCaseDto,
  DemoIdentityQueueDto,
  DemoIdentityStateDto,
  SubmitDemoIdentityDto,
} from './dto/demo-identity.dto';

@Injectable()
export class DemoIdentityService {
  constructor(
    private readonly config: ConfigService,
    private readonly supabase: SupabaseService,
  ) {}

  private client() {
    if (
      this.config.get('NODE_ENV') !== 'development' ||
      this.config.get('AJERNI_LOCAL_SUPABASE') !== 'true' ||
      this.config.get('AJERNI_LOCAL_DEMO_IDENTITY') !== 'true' ||
      getSupabaseOrigin(this.config) !== LOCAL_SUPABASE_ORIGIN
    ) {
      throw new NotFoundException('Identity demo is unavailable');
    }
    return this.supabase.getAdminClient();
  }

  async status(actor: string): Promise<DemoIdentityStateDto> {
    const { data, error } = await this.client()
      .rpc('read_demo_identity', { p_actor: actor })
      .overrideTypes<unknown, { merge: false }>();
    if (error || !data) throwDataApiError(error);
    return data as DemoIdentityStateDto;
  }

  async submit(
    actor: string,
    input: SubmitDemoIdentityDto,
  ): Promise<DemoIdentityCaseDto> {
    const { data, error } = await this.client()
      .rpc('submit_demo_identity', {
        p_actor: actor,
        p_scenario: input.scenario,
      })
      .overrideTypes<unknown, { merge: false }>();
    if (error || !data) throwDataApiError(error);
    return data as DemoIdentityCaseDto;
  }

  async queue(actor: string): Promise<DemoIdentityQueueDto> {
    const { data, error } = await this.client()
      .rpc('list_demo_identity_queue', { p_actor: actor })
      .overrideTypes<unknown, { merge: false }>();
    if (error || !data) throwDataApiError(error);
    return data as DemoIdentityQueueDto;
  }

  async decision(
    actor: string,
    id: string,
    input: DecideDemoIdentityDto,
  ): Promise<DemoIdentityCaseDto> {
    const { data, error } = await this.client()
      .rpc('review_demo_identity', {
        p_actor: actor,
        p_case: id,
        p_decision: input.decision,
      })
      .overrideTypes<unknown, { merge: false }>();
    if (error || !data) throwDataApiError(error);
    return data as DemoIdentityCaseDto;
  }
}
