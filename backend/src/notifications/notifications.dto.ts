import { OmitType, ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { ValidateIf, IsBoolean, IsIn, IsOptional, IsUUID, Matches } from 'class-validator';
import { PageLimitDto } from '../http/paging.dto';

export class InboxDeviceDto {
  @ApiProperty({ minLength: 20, maxLength: 2048, writeOnly: true })
  @Matches(/^[A-Za-z0-9_:.=-]{20,2048}$/)
  token!: string;

  @ApiProperty({ enum: ['android','ios'] })
  @IsIn(['android','ios'])
  platform!: 'android' | 'ios';
}

export class NotificationPreferencesDto {
  @ApiProperty()
  @IsBoolean()
  viewingReminders!: boolean;

  @ApiProperty()
  @IsBoolean()
  savedSearchAlerts!: boolean;

  @ApiProperty()
  @IsBoolean()
  paymentDueReminders!: boolean;
}

export class SaveNotificationPreferencesDto extends OmitType(
  NotificationPreferencesDto,
  ['paymentDueReminders'] as const,
) {
  @ApiPropertyOptional({ description: 'Omit to retain the existing payment reminder setting.' })
  @ValidateIf((_, value: unknown) => value !== undefined)
  @IsBoolean()
  paymentDueReminders?: boolean;
}

export class NotificationsQueryDto extends PageLimitDto {
  @ApiPropertyOptional({
    type: String,
    description: 'Cursor returned by the preceding page',
  })
  @IsOptional()
  @Matches(/^[1-9]\d{0,18}$/)
  cursor?: string;

  @ApiPropertyOptional({ enum: ['true', 'false'] })
  @IsOptional()
  @IsIn(['true', 'false'])
  unread?: 'true' | 'false';
}

const kinds = [
  'offer_received',
  'offer_countered',
  'offer_accepted',
  'offer_rejected',
  'offer_withdrawn',
  'message_received',
  'viewing_requested',
  'viewing_confirmed',
  'viewing_declined',
  'viewing_cancelled',
  'viewing_reminder',
  'contract_version_reviewed',
  'maintenance_requested',
  'maintenance_acknowledged',
  'maintenance_scheduled',
  'maintenance_completed',
  'saved_search_match',
  'lease_expiry_reminder',
  'demo_tenancy_active',
  'demo_renewal_draft',
  'renewal_proposed',
  'renewal_responded',
  'payment_due_reminder',
] as const;

export class NotificationDto {
  @ApiProperty({ format: 'uuid' })
  id!: string;
  @ApiProperty({ enum: kinds })
  kind!: (typeof kinds)[number];
  @ApiProperty({ format: 'uuid' })
  resourceId!: string;
  @ApiProperty({ format: 'date-time' })
  createdAt!: string;
  @ApiProperty({ type: String, format: 'date-time', nullable: true })
  readAt!: string | null;
}

export class NotificationPageDto {
  @ApiProperty({ type: [NotificationDto] })
  items!: NotificationDto[];
  @ApiProperty({ type: String, nullable: true })
  nextCursor!: string | null;
}

export class ReadNotificationsDto {
  @ApiProperty({
    format: 'uuid',
    description: 'Latest notification in the client snapshot',
  })
  @IsUUID()
  throughId!: string;
}

export class NotificationAcknowledgementDto {
  @ApiProperty({ format: 'uuid' })
  id!: string;
  @ApiProperty({ format: 'date-time' })
  readAt!: string;
}
