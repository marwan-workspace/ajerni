import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import type { AuthenticatedUser } from '../auth/supabase-auth.guard';
import { throwDataApiError } from '../supabase/data-api-error';
import { SupabaseService } from '../supabase/supabase.service';
import type {
  InboxDeviceDto,
  NotificationAcknowledgementDto,
  NotificationDto,
  NotificationPageDto,
  NotificationPreferencesDto,
  SaveNotificationPreferencesDto,
  NotificationsQueryDto,
} from './notifications.dto';

type NotificationRow = {
  id: string;
  notification_cursor: string;
  kind: NotificationDto['kind'];
  resource_id: string;
  created_at: string;
  read_at: string | null;
};

@Injectable()
export class NotificationsService {
  constructor(private readonly supabase: SupabaseService) {}

  async registerDevice(user: AuthenticatedUser, id: string, body: InboxDeviceDto) {
    const { error } = await this.supabase.getUserClient(user.accessToken)
      .rpc('register_inbox_device', { p_id: id, p_token: body.token, p_platform: body.platform });
    if (error) throwDataApiError(error);
  }

  async removeDevice(user: AuthenticatedUser, id: string) {
    const { error } = await this.supabase.getUserClient(user.accessToken)
      .rpc('remove_inbox_device', { p_id: id });
    if (error) throwDataApiError(error);
  }

  async list(
    user: AuthenticatedUser,
    input: NotificationsQueryDto,
  ): Promise<NotificationPageDto> {
    if (input.cursor && BigInt(input.cursor) > 9_223_372_036_854_775_807n) {
      throw new BadRequestException('Invalid notification cursor');
    }
    const limit = input.limit ?? 20;
    let rows = this.supabase
      .getUserClient(user.accessToken)
      .from('notifications')
      .select('id,notification_cursor,kind,resource_id,created_at,read_at')
      .order('notification_no', { ascending: false })
      .limit(limit + 1);
    if (input.cursor) rows = rows.lt('notification_no', input.cursor);
    if (input.unread === 'true') rows = rows.is('read_at', null);
    const { data, error } = await rows.returns<NotificationRow[]>();
    if (error || !data) throwDataApiError(error);
    return {
      items: data.slice(0, limit).map((row) => ({
        id: row.id,
        kind: row.kind,
        resourceId: row.resource_id,
        createdAt: row.created_at,
        readAt: row.read_at,
      })),
      nextCursor:
        data.length > limit ? data[limit - 1].notification_cursor : null,
    };
  }

  async preferences(
    user: AuthenticatedUser,
  ): Promise<NotificationPreferencesDto> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('read_my_notification_preferences')
      .overrideTypes<unknown, { merge: false }>();
    if (error) throwDataApiError(error);
    if (!data) throw new NotFoundException('Profile not initialized');
    return data as NotificationPreferencesDto;
  }

  async savePreferences(
    user: AuthenticatedUser,
    preferences: SaveNotificationPreferencesDto,
  ): Promise<NotificationPreferencesDto> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('set_my_notification_preferences', {
        p_viewing_reminders: preferences.viewingReminders,
        p_saved_search_alerts: preferences.savedSearchAlerts,
        ...(preferences.paymentDueReminders === undefined
          ? {}
          : { p_payment_due_reminders: preferences.paymentDueReminders }),
      })
      .overrideTypes<unknown, { merge: false }>();
    if (error || !data) throwDataApiError(error);
    return data as NotificationPreferencesDto;
  }

  async markAllRead(user: AuthenticatedUser, throughId: string): Promise<void> {
    const { error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('read_notifications_through', { p_through_id: throughId });
    if (error) throwDataApiError(error);
  }

  async markRead(
    user: AuthenticatedUser,
    id: string,
  ): Promise<NotificationAcknowledgementDto> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('read_notification', { p_id: id });
    if (error || typeof data !== 'string') throwDataApiError(error);
    return { id, readAt: data };
  }
}
