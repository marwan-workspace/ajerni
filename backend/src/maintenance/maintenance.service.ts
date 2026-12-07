import { Injectable, NotFoundException } from '@nestjs/common';
import type { AuthenticatedUser } from '../auth/supabase-auth.guard';
import { throwDataApiError } from '../supabase/data-api-error';
import { SupabaseService } from '../supabase/supabase.service';
import type {
  AdvanceMaintenance,
  MaintenanceDetail,
  MaintenancePage,
  MaintenanceQuery,
  MaintenanceSummary,
  SubmitMaintenance,
} from './maintenance.dto';

const columns =
  'id,contract_id,reported_by,title,priority,status,scheduled_for,created_at,updated_at';
type RequestRow = {
  id: string;
  contract_id: string;
  reported_by: string;
  title: string;
  priority: MaintenanceSummary['priority'];
  status: MaintenanceSummary['status'];
  scheduled_for: string | null;
  created_at: string;
  updated_at: string;
};
type EventRow = {
  id: string;
  actor_id: string;
  sequence: number;
  status: MaintenanceSummary['status'];
  note: string | null;
  scheduled_for: string | null;
  created_at: string;
};

function summary(row: RequestRow) {
  return {
    id: row.id,
    contractId: row.contract_id,
    reportedBy: row.reported_by,
    title: row.title,
    priority: row.priority,
    status: row.status,
    scheduledFor: row.scheduled_for,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  } satisfies MaintenanceSummary;
}

@Injectable()
export class MaintenanceService {
  constructor(private readonly supabase: SupabaseService) {}

  async list(
    user: AuthenticatedUser,
    query: MaintenanceQuery,
  ): Promise<MaintenancePage> {
    const client = this.supabase.getUserClient(user.accessToken);
    const { data: contract, error: contractError } = await client
      .from('contracts')
      .select('id')
      .eq('id', query.contractId)
      .maybeSingle();
    if (contractError) throwDataApiError(contractError);
    if (!contract) throw new NotFoundException();
    const limit = query.limit ?? 20;
    let rows = client
      .from('maintenance_requests')
      .select(columns)
      .eq('contract_id', query.contractId)
      .order('id')
      .limit(limit + 1);
    if (query.cursor) rows = rows.gt('id', query.cursor);
    const { data, error } = await rows.returns<RequestRow[]>();
    if (error || !data) throwDataApiError(error);
    return {
      items: data.slice(0, limit).map(summary),
      nextCursor: data.length > limit ? data[limit - 1].id : null,
    };
  }

  async find(user: AuthenticatedUser, id: string): Promise<MaintenanceDetail> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .from('maintenance_requests')
      .select(
        `${columns},description,maintenance_events(id,actor_id,sequence,status,note,scheduled_for,created_at)`,
      )
      .eq('id', id)
      .maybeSingle()
      .returns<
        | (RequestRow & { description: string; maintenance_events: EventRow[] })
        | null
      >();
    if (error) throwDataApiError(error);
    if (!data) throw new NotFoundException();
    return {
      ...summary(data),
      description: data.description,
      events: data.maintenance_events
        .sort((a, b) => a.sequence - b.sequence)
        .map((event) => ({
          id: event.id,
          actorId: event.actor_id,
          sequence: event.sequence,
          status: event.status,
          note: event.note,
          scheduledFor: event.scheduled_for,
          createdAt: event.created_at,
        })),
    };
  }

  async submit(
    user: AuthenticatedUser,
    key: string,
    input: SubmitMaintenance,
  ): Promise<MaintenanceDetail> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('submit_maintenance_request', {
        p_contract: input.contractId,
        p_key: key,
        p_title: input.title,
        p_description: input.description,
        p_priority: input.priority,
      });
    if (error || typeof data !== 'string') throwDataApiError(error);
    return this.find(user, data);
  }

  async advance(
    user: AuthenticatedUser,
    id: string,
    key: string,
    input: AdvanceMaintenance,
  ): Promise<MaintenanceDetail> {
    const { error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('advance_maintenance_request', {
        p_id: id,
        p_key: key,
        p_status: input.status,
        p_scheduled_for: input.scheduledFor ?? null,
        p_note: input.note ?? null,
      });
    if (error) throwDataApiError(error);
    return this.find(user, id);
  }
}
