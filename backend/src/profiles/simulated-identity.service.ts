import { Injectable } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { throwDataApiError } from '../supabase/data-api-error';
import { requireLocalSimulation } from '../supabase/local-simulated';
import { SupabaseService } from '../supabase/supabase.service';
import type {
  DecideSimulatedIdentityDto,
  SimulatedIdentityCaseDto,
  SimulatedIdentityQueueDto,
  SimulatedIdentityStateDto,
  SubmitSimulatedIdentityDto,
} from './dto/simulated-identity.dto';

@Injectable()
export class SimulatedIdentityService {
  constructor(
    private readonly config: ConfigService,
    private readonly supabase: SupabaseService,
  ) {}

  private client() {
    requireLocalSimulation(this.config, 'identity');
    return this.supabase.getAdminClient();
  }

  async status(actor: string): Promise<SimulatedIdentityStateDto> {
    const { data, error } = await this.client()
      .rpc('read_demo_identity', { p_actor: actor })
      .overrideTypes<unknown, { merge: false }>();
    if (error || !data) throwDataApiError(error);
    return data as SimulatedIdentityStateDto;
  }

  async submit(
    actor: string,
    input: SubmitSimulatedIdentityDto,
  ): Promise<SimulatedIdentityCaseDto> {
    const { data, error } = await this.client()
      .rpc('submit_demo_identity', {
        p_actor: actor,
        p_scenario: input.scenario,
      })
      .overrideTypes<unknown, { merge: false }>();
    if (error || !data) throwDataApiError(error);
    return data as SimulatedIdentityCaseDto;
  }

  async queue(actor: string): Promise<SimulatedIdentityQueueDto> {
    const { data, error } = await this.client()
      .rpc('list_demo_identity_queue', { p_actor: actor })
      .overrideTypes<unknown, { merge: false }>();
    if (error || !data) throwDataApiError(error);
    return data as SimulatedIdentityQueueDto;
  }

  async decision(
    actor: string,
    id: string,
    input: DecideSimulatedIdentityDto,
  ): Promise<SimulatedIdentityCaseDto> {
    const { data, error } = await this.client()
      .rpc('review_demo_identity', {
        p_actor: actor,
        p_case: id,
        p_decision: input.decision,
      })
      .overrideTypes<unknown, { merge: false }>();
    if (error || !data) throwDataApiError(error);
    return data as SimulatedIdentityCaseDto;
  }
}
