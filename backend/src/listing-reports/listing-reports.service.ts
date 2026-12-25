import { Injectable, NotFoundException } from '@nestjs/common';
import type { AuthenticatedUser } from '../auth/supabase-auth.guard';
import type { UuidPageDto } from '../http/paging.dto';
import { throwDataApiError } from '../supabase/data-api-error';
import { SupabaseService } from '../supabase/supabase.service';
import type { FalseListingSignalsDto } from './false-listing-signals.dto';
import { similarPhotoSignals } from './photo-similarity';
import type {
  ListingReportDto,
  ListingReportPageDto,
  ListingReportQueuePageDto,
  ListingReportQueueQueryDto,
  ReviewListingReportDto,
  SubmitListingReportDto,
} from './listing-reports.dto';

type ReportRow = {
  id: string;
  property_id: string;
  reason: ListingReportDto['reason'];
  status: ListingReportDto['status'];
  created_at: string;
  updated_at: string;
};

type QueueRow = ReportRow & {
  details: string | null;
  reviewed_by: string | null;
  rationale: string | null;
  reviewed_at: string | null;
};

const receiptColumns = 'id,property_id,reason,status,created_at,updated_at';

function receipt(report: ReportRow) {
  return {
    id: report.id,
    propertyId: report.property_id,
    reason: report.reason,
    status: report.status,
    createdAt: report.created_at,
    updatedAt: report.updated_at,
  } satisfies ListingReportDto;
}

@Injectable()
export class ListingReportsService {
  constructor(private readonly supabase: SupabaseService) {}

  async access(user: AuthenticatedUser): Promise<{ allowed: boolean }> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('has_listing_moderation_access');
    if (error || typeof data !== 'boolean') throwDataApiError(error);
    return { allowed: data };
  }

  async listMine(
    user: AuthenticatedUser,
    input: UuidPageDto,
  ): Promise<ListingReportPageDto> {
    const limit = input.limit ?? 20;
    let query = this.supabase
      .getUserClient(user.accessToken)
      .from('listing_reports')
      .select(receiptColumns)
      .order('id')
      .limit(limit + 1);
    if (input.cursor) query = query.gt('id', input.cursor);
    const { data, error } = await query.returns<ReportRow[]>();
    if (error || !data) throwDataApiError(error);
    return {
      items: data.slice(0, limit).map(receipt),
      nextCursor: data.length > limit ? data[limit - 1].id : null,
    };
  }

  async submit(
    user: AuthenticatedUser,
    key: string,
    input: SubmitListingReportDto,
  ): Promise<ListingReportDto> {
    const client = this.supabase.getUserClient(user.accessToken);
    const { data: id, error } = await client.rpc('submit_listing_report', {
      p_property_id: input.propertyId,
      p_request_id: key,
      p_reason: input.reason,
      p_details: input.details ?? null,
    });
    if (error || typeof id !== 'string') throwDataApiError(error);
    const { data, error: readError } = await client
      .from('listing_reports')
      .select(receiptColumns)
      .eq('id', id)
      .maybeSingle()
      .returns<ReportRow | null>();
    if (readError) throwDataApiError(readError);
    if (!data) throw new NotFoundException();
    return receipt(data);
  }

  async falseListingSignals(
    user: AuthenticatedUser,
    includeGallery = false,
  ): Promise<FalseListingSignalsDto> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc(includeGallery ? 'list_listing_photo_reuse' : 'list_false_listing_signals')
      .overrideTypes<unknown, { merge: false }>();
    if (error || !data) throwDataApiError(error);
    const signals = data as FalseListingSignalsDto;
    if (includeGallery && signals.items.length < 20)
      signals.items.push(
        ...(await similarPhotoSignals(
          this.supabase.getUserClient(user.accessToken),
          signals.items,
        )).slice(0, 20 - signals.items.length),
      );
    return signals;
  }

  async queue(
    user: AuthenticatedUser,
    input: ListingReportQueueQueryDto,
  ): Promise<ListingReportQueuePageDto> {
    const limit = input.limit ?? 20;
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('list_listing_report_queue', {
        p_status: input.status ?? 'submitted',
        p_cursor: input.cursor ?? null,
        p_limit: limit + 1,
      })
      .returns<QueueRow[]>();
    if (error || !Array.isArray(data)) throwDataApiError(error);
    return {
      items: data.slice(0, limit).map((row) => ({
        ...receipt(row),
        details: row.details,
        reviewedBy: row.reviewed_by,
        rationale: row.rationale,
        reviewedAt: row.reviewed_at,
      })),
      nextCursor: data.length > limit ? data[limit - 1].id : null,
    };
  }

  async decide(
    user: AuthenticatedUser,
    id: string,
    input: ReviewListingReportDto,
  ): Promise<void> {
    const { error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('decide_listing_report', {
        p_report_id: id,
        p_decision: input.decision,
        p_rationale: input.rationale,
      });
    if (error) throwDataApiError(error);
  }
}
