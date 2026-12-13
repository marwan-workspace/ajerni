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

type VersionWithReviews = {
  contract_version_reviews: ReviewRow[];
  contract_demo_review_copies: { sha256: string; frozen_at: string } | null;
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
      .select(
        'contract_version_reviews(' +
          fields +
          '),contract_demo_review_copies(sha256,frozen_at)',
      )
      .eq('contract_id', contractId)
      .eq('id', versionId)
      .order('created_at', { referencedTable: 'contract_version_reviews' })
      .order('id', { referencedTable: 'contract_version_reviews' })
      .maybeSingle()
      .returns<VersionWithReviews | null>();
    if (versionError) throwDataApiError(versionError);
    if (!version) throw new NotFoundException('Contract version not found');
    const reviews = version.contract_version_reviews.map(review);
    const copy = version.contract_demo_review_copies;
    const state = reviews.some((row) => row.decision === 'changes_requested')
      ? 'changes_requested'
      : reviews.length === 2
        ? 'both_approved'
        : reviews.length === 1
          ? 'one_approved'
          : 'awaiting_review';
    return {
      state,
      reviews,
      frozenReviewCopy: copy
        ? { sha256: copy.sha256, frozenAt: copy.frozen_at }
        : null,
    };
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
