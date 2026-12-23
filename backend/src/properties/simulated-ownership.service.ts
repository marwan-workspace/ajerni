import { Injectable } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { throwDataApiError } from '../supabase/data-api-error';
import { requireLocalSimulation } from '../supabase/local-simulated';
import { SupabaseService } from '../supabase/supabase.service';
import type {
  DecideSimulatedOwnershipDto,
  SimulatedOwnershipCaseDto,
  SimulatedOwnershipQueueDto,
  SimulatedOwnershipStateDto,
  SubmitSimulatedOwnershipDto,
} from './dto/simulated-ownership.dto';

@Injectable()
export class SimulatedOwnershipService {
  constructor(
    private readonly config: ConfigService,
    private readonly supabase: SupabaseService,
  ) {}

  private async run<T>(
    operation: string,
    arguments_: Record<string, string>,
  ): Promise<T> {
    requireLocalSimulation(this.config, 'ownership');

    const { data, error } = await this.supabase
      .getAdminClient()
      .rpc(operation, arguments_)
      .overrideTypes<T, { merge: false }>();
    if (error || !data) throwDataApiError(error);
    return data as T;
  }

  status(actor: string, listing: string) {
    return this.run<SimulatedOwnershipStateDto>('read_demo_ownership', {
      p_actor: actor,
      p_listing: listing,
    });
  }

  submit(actor: string, listing: string, input: SubmitSimulatedOwnershipDto) {
    return this.run<SimulatedOwnershipCaseDto>('submit_demo_ownership', {
      p_actor: actor,
      p_listing: listing,
      p_scenario: input.scenario,
    });
  }

  queue(actor: string) {
    return this.run<SimulatedOwnershipQueueDto>('list_demo_ownership_queue', {
      p_actor: actor,
    });
  }

  decide(actor: string, id: string, input: DecideSimulatedOwnershipDto) {
    return this.run<SimulatedOwnershipCaseDto>('review_demo_ownership', {
      p_actor: actor,
      p_case: id,
      p_decision: input.decision,
    });
  }
}
