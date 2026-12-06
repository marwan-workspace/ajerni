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
  ConversationDto,
  ConversationPageDto,
  MessageDto,
  MessagePageDto,
  MessagesQueryDto,
} from './messaging.dto';

const conversations = 'id,property_id,inquirer_id,owner_id,created_at';
const messages = 'id,sender_id,body,created_at,message_cursor';

type ConversationRow = {
  id: string;
  property_id: string;
  inquirer_id: string;
  owner_id: string;
  created_at: string;
};
type MessageRow = {
  id: string;
  sender_id: string;
  body: string;
  created_at: string;
  message_cursor: string;
};

function conversation(row: ConversationRow): ConversationDto {
  return {
    id: row.id,
    propertyId: row.property_id,
    inquirerId: row.inquirer_id,
    ownerId: row.owner_id,
    createdAt: row.created_at,
  };
}

function message(row: MessageRow): MessageDto {
  return {
    id: row.id,
    senderId: row.sender_id,
    body: row.body,
    createdAt: row.created_at,
  };
}

@Injectable()
export class MessagingService {
  constructor(private readonly supabase: SupabaseService) {}

  async list(
    user: AuthenticatedUser,
    input: UuidPageDto,
  ): Promise<ConversationPageDto> {
    const limit = input.limit ?? 20;
    let rows = this.supabase
      .getUserClient(user.accessToken)
      .from('listing_conversations')
      .select(conversations)
      .order('id')
      .limit(limit + 1);
    if (input.cursor) rows = rows.gt('id', input.cursor);
    const { data, error } = await rows.returns<ConversationRow[]>();
    if (error || !data) throwDataApiError(error);
    return {
      items: data.slice(0, limit).map(conversation),
      nextCursor: data.length > limit ? data[limit - 1].id : null,
    };
  }

  async find(user: AuthenticatedUser, id: string): Promise<ConversationDto> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .from('listing_conversations')
      .select(conversations)
      .eq('id', id)
      .maybeSingle()
      .returns<ConversationRow | null>();
    if (error) throwDataApiError(error);
    if (!data) throw new NotFoundException('Conversation not found');
    return conversation(data);
  }

  async open(
    user: AuthenticatedUser,
    propertyId: string,
  ): Promise<ConversationDto> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('open_listing_conversation', { p_property_id: propertyId });
    if (error || typeof data !== 'string') throwDataApiError(error);
    return this.find(user, data);
  }

  async listMessages(
    user: AuthenticatedUser,
    id: string,
    input: MessagesQueryDto,
  ): Promise<MessagePageDto> {
    if (input.cursor && BigInt(input.cursor) > 9_223_372_036_854_775_807n) {
      throw new BadRequestException('Invalid message cursor');
    }
    await this.find(user, id);
    const limit = input.limit ?? 20;
    let rows = this.supabase
      .getUserClient(user.accessToken)
      .from('listing_messages')
      .select(messages)
      .eq('conversation_id', id)
      .order('message_no', { ascending: false })
      .limit(limit + 1);
    if (input.cursor) rows = rows.lt('message_no', input.cursor);
    const { data, error } = await rows.returns<MessageRow[]>();
    if (error || !data) throwDataApiError(error);
    return {
      items: data.slice(0, limit).map(message),
      nextCursor: data.length > limit ? data[limit - 1].message_cursor : null,
    };
  }

  async send(
    user: AuthenticatedUser,
    id: string,
    key: string,
    body: string,
  ): Promise<MessageDto> {
    const client = this.supabase.getUserClient(user.accessToken);
    const { data: messageId, error: writeError } = await client.rpc(
      'send_listing_message',
      { p_conversation_id: id, p_request_id: key, p_body: body },
    );
    if (writeError || typeof messageId !== 'string')
      throwDataApiError(writeError);
    const { data, error } = await client
      .from('listing_messages')
      .select(messages)
      .eq('conversation_id', id)
      .eq('id', messageId)
      .single()
      .returns<MessageRow>();
    if (error || !data) throwDataApiError(error);
    return message(data);
  }
}
