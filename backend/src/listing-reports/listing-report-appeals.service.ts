import { Injectable, NotFoundException } from '@nestjs/common';
import type { AuthenticatedUser } from '../auth/supabase-auth.guard';
import { throwDataApiError } from '../supabase/data-api-error';
import { SupabaseService } from '../supabase/supabase.service';
import type {
  DecideListingReportAppealDto,
  ListingReportAppealDto,
  ListingReportAppealQueueItemDto,
  ListingReportAppealQueuePageDto,
  ListingReportAppealQueueQueryDto,
} from './listing-report-appeals.dto';

type AppealRow = {
  report_id: string;
  status: ListingReportAppealDto['status'];
  created_at: string;
  updated_at: string;
};

type QueueRow = AppealRow & {
  property_id: string;
  report_reason: ListingReportAppealQueueItemDto['reportReason'];
  report_details: string | null;
  grounds: string;
  dismissal_rationale: string;
  reviewed_by: string | null;
  rationale: string | null;
  reviewed_at: string | null;
};

function receipt(row: AppealRow) {
  return {
    reportId: row.report_id,
    status: row.status,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  } satisfies ListingReportAppealDto;
}

@Injectable()
export class ListingReportAppealsService {
  constructor(private readonly supabase: SupabaseService) {}

  async findMine(
    user: AuthenticatedUser,
    reportId: string,
  ): Promise<ListingReportAppealDto> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .from('listing_report_appeals')
      .select('report_id,status,created_at,updated_at')
      .eq('report_id', reportId)
      .maybeSingle()
      .returns<AppealRow | null>();
    if (error) throwDataApiError(error);
    if (!data) throw new NotFoundException();
    return receipt(data);
  }

  async submit(
    user: AuthenticatedUser,
    reportId: string,
    grounds: string,
  ): Promise<ListingReportAppealDto> {
    const { error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('submit_listing_report_appeal', {
        p_report_id: reportId,
        p_grounds: grounds,
      });
    if (error) throwDataApiError(error);
    return this.findMine(user, reportId);
  }

  async queue(
    user: AuthenticatedUser,
    input: ListingReportAppealQueueQueryDto,
  ): Promise<ListingReportAppealQueuePageDto> {
    const limit = input.limit ?? 20;
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('list_listing_report_appeal_queue', {
        p_status: input.status ?? 'submitted',
        p_cursor: input.cursor ?? null,
        p_limit: limit + 1,
      })
      .returns<QueueRow[]>();
    if (error || !Array.isArray(data)) throwDataApiError(error);
    return {
      items: data.slice(0, limit).map((row) => ({
        ...receipt(row),
        propertyId: row.property_id,
        reportReason: row.report_reason,
        reportDetails: row.report_details,
        grounds: row.grounds,
        dismissalRationale: row.dismissal_rationale,
        reviewedBy: row.reviewed_by,
        rationale: row.rationale,
        reviewedAt: row.reviewed_at,
      })),
      nextCursor: data.length > limit ? data[limit - 1].report_id : null,
    };
  }

  async decide(
    user: AuthenticatedUser,
    reportId: string,
    input: DecideListingReportAppealDto,
  ): Promise<void> {
    const { error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('decide_listing_report_appeal', {
        p_report_id: reportId,
        p_decision: input.decision,
        p_rationale: input.rationale,
      });
    if (error) throwDataApiError(error);
  }
}
