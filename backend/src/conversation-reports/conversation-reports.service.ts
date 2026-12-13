import { Injectable } from '@nestjs/common';
import type { AuthenticatedUser } from '../auth/supabase-auth.guard';
import { throwDataApiError } from '../supabase/data-api-error';
import { SupabaseService } from '../supabase/supabase.service';
import type {
  ConversationReportAccess,
  ConversationReportDto,
  ConversationReportPage,
  ConversationReportQuery,
  ConversationReportReceipt,
  DecideConversationReportDto,
  SubmitConversationReportDto,
} from './conversation-reports.dto';

type ReportRow = Pick<
  ConversationReportDto,
  'id' | 'kind' | 'reason' | 'status'
> & {
  created_at: string;
  details: string | null;
  evidence: string | null;
  rationale: string | null;
  subject_id: string | null;
};

@Injectable()
export class ConversationReportsService {
  constructor(private readonly supabase: SupabaseService) {}

  async submit(
    user: AuthenticatedUser,
    request: string,
    input: SubmitConversationReportDto,
  ): Promise<ConversationReportReceipt> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('submit_conversation_report', {
        p_thread: input.conversationId,
        p_kind: input.kind,
        p_message: input.messageId ?? null,
        p_request: request,
        p_reason: input.reason,
        p_details: input.details ?? null,
      });
    if (error || typeof data !== 'string') throwDataApiError(error);
    return { id: data };
  }

  async access(user: AuthenticatedUser): Promise<ConversationReportAccess> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('has_conversation_report_review_access');
    if (error || typeof data !== 'boolean') throwDataApiError(error);
    return { allowed: data };
  }

  async list(
    user: AuthenticatedUser,
    query: ConversationReportQuery,
    staff: boolean,
  ): Promise<ConversationReportPage> {
    const limit = query.limit ?? 20;
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('list_conversation_reports', {
        p_staff: staff,
        p_status: query.status ?? (staff ? 'submitted' : null),
        p_cursor: query.cursor ?? null,
        p_limit: limit + 1,
      })
      .returns<ReportRow[]>();
    if (error || !Array.isArray(data)) throwDataApiError(error);
    return {
      items: data.slice(0, limit).map((row) => ({
        id: row.id,
        kind: row.kind,
        reason: row.reason,
        status: row.status,
        createdAt: row.created_at,
        ...(staff && row.details ? { details: row.details } : {}),
        ...(staff && row.evidence ? { evidence: row.evidence } : {}),
        ...(staff && row.rationale ? { rationale: row.rationale } : {}),
        ...(staff && row.subject_id ? { subjectId: row.subject_id } : {}),
      })),
      nextCursor: data.length > limit ? data[limit - 1].id : null,
    };
  }

  async decide(
    user: AuthenticatedUser,
    id: string,
    input: DecideConversationReportDto,
  ): Promise<void> {
    const { error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('decide_conversation_report', {
        p_id: id,
        p_decision: input.decision,
        p_rationale: input.rationale,
      });
    if (error) throwDataApiError(error);
  }
}
