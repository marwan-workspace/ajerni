import { Injectable, NotFoundException } from '@nestjs/common';
import type { AuthenticatedUser } from '../auth/supabase-auth.guard';
import { throwDataApiError } from '../supabase/data-api-error';
import { SupabaseService } from '../supabase/supabase.service';
import type {
  RecordVersionReviewDto,
  VersionReviewDto,
  VersionReviewsDto,
} from './dto/version-review.dto';

const fields = 'id,version_id,reviewer_id,decision,note,created_at';
type ReviewRow = {
  id: string;
  version_id: string;
  reviewer_id: string;
  decision: VersionReviewDto['decision'];
  note: string | null;
  created_at: string;
};

function review(row: ReviewRow): VersionReviewDto {
  return {
    id: row.id,
    versionId: row.version_id,
    reviewerId: row.reviewer_id,
    decision: row.decision,
    note: row.note,
    createdAt: row.created_at,
  };
}

@Injectable()
export class ContractReviewsService {
  constructor(private readonly supabase: SupabaseService) {}

  async list(
    user: AuthenticatedUser,
    contractId: string,
    versionId: string,
  ): Promise<VersionReviewsDto> {
    const client = this.supabase.getUserClient(user.accessToken);
    const { data: version, error: versionError } = await client
      .from('contract_versions')
      .select('id')
      .eq('contract_id', contractId)
      .eq('id', versionId)
      .maybeSingle();
    if (versionError) throwDataApiError(versionError);
    if (!version) throw new NotFoundException('Contract version not found');
    const { data, error } = await client
      .from('contract_version_reviews')
      .select(fields)
      .eq('version_id', versionId)
      .order('created_at')
      .order('id')
      .returns<ReviewRow[]>();
    if (error || !data) throwDataApiError(error);
    const reviews = data.map(review);
    const state = reviews.some((row) => row.decision === 'changes_requested')
      ? 'changes_requested'
      : reviews.length === 2
        ? 'both_approved'
        : reviews.length === 1
          ? 'one_approved'
          : 'awaiting_review';
    return { state, reviews };
  }

  async record(
    user: AuthenticatedUser,
    contractId: string,
    versionId: string,
    input: RecordVersionReviewDto,
  ): Promise<VersionReviewDto> {
    const client = this.supabase.getUserClient(user.accessToken);
    const { data: id, error: writeError } = await client.rpc(
      'record_contract_version_review',
      {
        p_contract_id: contractId,
        p_version_id: versionId,
        p_decision: input.decision,
        p_note: input.note ?? null,
      },
    );
    if (writeError || typeof id !== 'string') throwDataApiError(writeError);
    const { data, error } = await client
      .from('contract_version_reviews')
      .select(fields)
      .eq('id', id)
      .eq('version_id', versionId)
      .single()
      .returns<ReviewRow>();
    if (error || !data) throwDataApiError(error);
    return review(data);
  }
}
