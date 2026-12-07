import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import type { AuthenticatedUser } from '../auth/supabase-auth.guard';
import type { UuidPageDto } from '../http/paging.dto';
import { throwDataApiError } from '../supabase/data-api-error';
import { SupabaseService } from '../supabase/supabase.service';
import type {
  RequestViewingDto,
  ViewingAction,
  ViewingDto,
  ViewingPageDto,
} from './viewings.dto';

const columns =
  'id,conversation_id,inquirer_id,owner_id,starts_at,duration_minutes,status,changed_by,created_at,updated_at';
type ViewingRow = {
  id: string;
  conversation_id: string;
  inquirer_id: string;
  owner_id: string;
  starts_at: string;
  duration_minutes: number;
  status: ViewingDto['status'];
  changed_by: string;
  created_at: string;
  updated_at: string;
};

function viewing(row: ViewingRow): ViewingDto {
  return {
    id: row.id,
    conversationId: row.conversation_id,
    inquirerId: row.inquirer_id,
    ownerId: row.owner_id,
    startsAt: row.starts_at,
    durationMinutes: row.duration_minutes,
    status: row.status,
    changedBy: row.changed_by,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  };
}

@Injectable()
export class ViewingsService {
  constructor(private readonly supabase: SupabaseService) {}

  async list(
    user: AuthenticatedUser,
    conversationId: string,
    query: UuidPageDto,
  ): Promise<ViewingPageDto> {
    const client = this.supabase.getUserClient(user.accessToken);
    const { data: thread, error: threadError } = await client
      .from('listing_conversations')
      .select('id')
      .eq('id', conversationId)
      .maybeSingle();
    if (threadError) throwDataApiError(threadError);
    if (!thread) throw new NotFoundException('Conversation not found');
    const limit = query.limit ?? 20;
    let rows = client
      .from('viewing_appointments')
      .select(columns)
      .eq('conversation_id', conversationId)
      .order('id')
      .limit(limit + 1);
    if (query.cursor) rows = rows.gt('id', query.cursor);
    const { data, error } = await rows.returns<ViewingRow[]>();
    if (error || !data) throwDataApiError(error);
    return {
      items: data.slice(0, limit).map(viewing),
      nextCursor: data.length > limit ? data[limit - 1].id : null,
    };
  }

  async find(user: AuthenticatedUser, id: string): Promise<ViewingDto> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .from('viewing_appointments')
      .select(columns)
      .eq('id', id)
      .maybeSingle()
      .returns<ViewingRow | null>();
    if (error) throwDataApiError(error);
    if (!data) throw new NotFoundException('Viewing not found');
    return viewing(data);
  }

  async request(
    user: AuthenticatedUser,
    key: string,
    input: RequestViewingDto,
  ): Promise<ViewingDto> {
    const instant = new Date(input.startsAt);
    if (!Number.isFinite(instant.getTime()))
      throw new BadRequestException('Invalid viewing time');
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('request_listing_viewing', {
        p_conversation_id: input.conversationId,
        p_request_id: key,
        p_starts_at: instant.toISOString(),
        p_duration_minutes: input.durationMinutes,
      });
    if (error || typeof data !== 'string') throwDataApiError(error);
    return this.find(user, data);
  }

  async decide(
    user: AuthenticatedUser,
    id: string,
    action: ViewingAction,
  ): Promise<ViewingDto> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('decide_listing_viewing', { p_id: id, p_action: action });
    if (error || typeof data !== 'string') throwDataApiError(error);
    return this.find(user, data);
  }
}
