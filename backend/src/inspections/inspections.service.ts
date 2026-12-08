import { Injectable, NotFoundException } from '@nestjs/common';
import type { AuthenticatedUser } from '../auth/supabase-auth.guard';
import { throwDataApiError } from '../supabase/data-api-error';
import { SupabaseService } from '../supabase/supabase.service';
import type {
  InspectionDetailDto,
  InspectionFindingDto,
  InspectionListQueryDto,
  InspectionPageDto,
  InspectionSummaryDto,
  SubmitInspectionDto,
} from './dto/handover-inspection.dto';

import type {
  InspectionReviewDto,
  RespondToInspectionDto,
} from './dto/inspection-review.dto';

const columns = 'id,contract_id,inspector_id,type,inspection_date';
type InspectionRow = {
  id: string;
  contract_id: string;
  inspector_id: string;
  type: InspectionSummaryDto['type'];
  inspection_date: string;
};

function summary(row: InspectionRow) {
  return {
    id: row.id,
    contractId: row.contract_id,
    inspectorId: row.inspector_id,
    type: row.type,
    submittedAt: row.inspection_date,
  } satisfies InspectionSummaryDto;
}

@Injectable()
export class InspectionsService {
  constructor(private readonly supabase: SupabaseService) {}

  async list(
    user: AuthenticatedUser,
    query: InspectionListQueryDto,
  ): Promise<InspectionPageDto> {
    const client = this.supabase.getUserClient(user.accessToken);
    const { data: contract, error: contractError } = await client
      .from('contracts')
      .select('id')
      .eq('id', query.contractId)
      .maybeSingle();
    if (contractError) throwDataApiError(contractError);
    if (!contract) throw new NotFoundException('Contract not found');
    const limit = query.limit ?? 20;
    let rows = client
      .from('inspections')
      .select(columns)
      .eq('contract_id', query.contractId)
      .order('id')
      .limit(limit + 1);
    if (query.cursor) rows = rows.gt('id', query.cursor);
    const { data, error } = await rows.returns<InspectionRow[]>();
    if (error || !data) throwDataApiError(error);
    return {
      items: data.slice(0, limit).map(summary),
      nextCursor: data.length > limit ? data[limit - 1].id : null,
    };
  }

  async find(
    user: AuthenticatedUser,
    id: string,
  ): Promise<InspectionDetailDto> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .from('inspections')
      .select(
        columns +
          ',summary_notes,inspection_findings(position,room,item,condition,note)',
      )
      .eq('id', id)
      .maybeSingle()
      .returns<
        | (InspectionRow & {
            summary_notes: string | null;
            inspection_findings: InspectionFindingDto[];
          })
        | null
      >();
    if (error) throwDataApiError(error);
    if (!data) throw new NotFoundException('Inspection not found');
    return {
      ...summary(data),
      summaryNotes: data.summary_notes,
      findings: data.inspection_findings.sort(
        (a, b) => a.position - b.position,
      ),
    };
  }

  async review(
    user: AuthenticatedUser,
    id: string,
  ): Promise<InspectionReviewDto> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('read_inspection_review', { p_id: id })
      .overrideTypes<unknown, { merge: false }>();
    if (
      error ||
      !data ||
      typeof data !== 'object' ||
      !('mayRespond' in data) ||
      typeof data.mayRespond !== 'boolean' ||
      !('response' in data)
    ) {
      throwDataApiError(error);
    }
    return data as InspectionReviewDto;
  }

  async respond(
    user: AuthenticatedUser,
    id: string,
    input: RespondToInspectionDto,
  ): Promise<InspectionReviewDto> {
    const { error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('respond_to_inspection', {
        p_id: id,
        p_decision: input.decision,
        p_note: input.note ?? null,
      });
    if (error) throwDataApiError(error);
    return this.review(user, id);
  }

  async submit(
    user: AuthenticatedUser,
    requestId: string,
    input: SubmitInspectionDto,
  ): Promise<InspectionDetailDto> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('submit_handover_inspection', {
        p_contract_id: input.contractId,
        p_request_id: requestId,
        p_type: input.type,
        p_summary_notes: input.summaryNotes ?? null,
        p_findings: input.findings.map(({ room, item, condition, note }) => ({
          room,
          item,
          condition,
          note: note ?? null,
        })),
      });
    if (error || typeof data !== 'string') throwDataApiError(error);
    return this.find(user, data);
  }
}
