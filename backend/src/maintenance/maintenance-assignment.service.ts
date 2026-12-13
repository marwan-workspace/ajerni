import { Injectable } from '@nestjs/common';
import type { AuthenticatedUser } from '../auth/supabase-auth.guard';
import { throwDataApiError } from '../supabase/data-api-error';
import { SupabaseService } from '../supabase/supabase.service';
import type {
  MaintenanceAssignmentDto,
  SetMaintenanceAssignmentDto,
} from './maintenance-assignment.dto';

@Injectable()
export class MaintenanceAssignmentService {
  constructor(private readonly supabase: SupabaseService) {}

  async read(
    user: AuthenticatedUser,
    id: string,
    before?: number,
  ): Promise<MaintenanceAssignmentDto> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('list_maintenance_assignments', {
        p_id: id,
        p_before: before ?? null,
      })
      .overrideTypes<unknown, { merge: false }>();
    if (
      error ||
      !data ||
      typeof data !== 'object' ||
      !('maintenanceId' in data) ||
      data.maintenanceId !== id.toLowerCase() ||
      !('events' in data) ||
      !Array.isArray(data.events)
    ) {
      throwDataApiError(error);
    }
    return data as MaintenanceAssignmentDto;
  }

  async assign(
    user: AuthenticatedUser,
    id: string,
    key: string,
    input: SetMaintenanceAssignmentDto,
  ) {
    const { error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('assign_maintenance_coordinator', {
        p_id: id,
        p_key: key,
        p_expected: input.expectedEventId ?? null,
        p_coordinator:
          input.coordinator === 'unassigned' ? null : input.coordinator,
      });
    if (error) throwDataApiError(error);
    return this.read(user, id);
  }
}
