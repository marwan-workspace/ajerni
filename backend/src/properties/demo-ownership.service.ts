import { Injectable, NotFoundException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { throwDataApiError } from '../supabase/data-api-error';
import {
  getSupabaseOrigin,
  LOCAL_SUPABASE_ORIGIN,
} from '../supabase/supabase-origin';
import { SupabaseService } from '../supabase/supabase.service';
import type {
  DecideDemoOwnershipDto,
  DemoOwnershipCaseDto,
  DemoOwnershipQueueDto,
  DemoOwnershipStateDto,
  SubmitDemoOwnershipDto,
} from './dto/demo-ownership.dto';

@Injectable()
export class DemoOwnershipService {
  constructor(
    private readonly config: ConfigService,
    private readonly supabase: SupabaseService,
  ) {}

  private async run<T>(
    operation: string,
    arguments_: Record<string, string>,
  ): Promise<T> {
    if (
      this.config.get('NODE_ENV') !== 'development' ||
      this.config.get('AJERNI_LOCAL_SUPABASE') !== 'true' ||
      this.config.get('AJERNI_LOCAL_DEMO_OWNERSHIP') !== 'true' ||
      getSupabaseOrigin(this.config) !== LOCAL_SUPABASE_ORIGIN
    ) {
      throw new NotFoundException('Ownership demo is unavailable');
    }

    const { data, error } = await this.supabase
      .getAdminClient()
      .rpc(operation, arguments_)
      .overrideTypes<T, { merge: false }>();
    if (error || !data) throwDataApiError(error);
    return data as T;
  }

  status(actor: string, listing: string) {
    return this.run<DemoOwnershipStateDto>('read_demo_ownership', {
      p_actor: actor,
      p_listing: listing,
    });
  }

  submit(actor: string, listing: string, input: SubmitDemoOwnershipDto) {
    return this.run<DemoOwnershipCaseDto>('submit_demo_ownership', {
      p_actor: actor,
      p_listing: listing,
      p_scenario: input.scenario,
    });
  }

  queue(actor: string) {
    return this.run<DemoOwnershipQueueDto>('list_demo_ownership_queue', {
      p_actor: actor,
    });
  }

  decide(actor: string, id: string, input: DecideDemoOwnershipDto) {
    return this.run<DemoOwnershipCaseDto>('review_demo_ownership', {
      p_actor: actor,
      p_case: id,
      p_decision: input.decision,
    });
  }
}
