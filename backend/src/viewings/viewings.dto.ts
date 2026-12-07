import { ApiProperty } from '@nestjs/swagger';
import {
  IsDateString,
  IsInt,
  IsUUID,
  Matches,
  Max,
  Min,
} from 'class-validator';

export class RequestViewingDto {
  @ApiProperty({ format: 'uuid' })
  @IsUUID()
  conversationId!: string;

  @ApiProperty({
    format: 'date-time',
    description: 'RFC 3339 timestamp with an explicit offset',
  })
  @Matches(
    /^(?!0000)\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,3})?(?:Z|[+-]\d{2}:\d{2})$/,
  )
  @IsDateString({ strict: true, strictSeparator: true })
  startsAt!: string;

  @ApiProperty({ minimum: 15, maximum: 120 })
  @IsInt()
  @Min(15)
  @Max(120)
  durationMinutes!: number;
}

const statuses = ['requested', 'confirmed', 'declined', 'cancelled'] as const;
export const viewingActions = {
  confirm: 'confirm',
  decline: 'decline',
  cancel: 'cancel',
} as const;
export type ViewingAction = keyof typeof viewingActions;

export class ViewingDto {
  @ApiProperty({ format: 'uuid' })
  id!: string;
  @ApiProperty({ format: 'uuid' })
  conversationId!: string;
  @ApiProperty({ format: 'uuid' })
  inquirerId!: string;
  @ApiProperty({ format: 'uuid' })
  ownerId!: string;
  @ApiProperty({ format: 'date-time' })
  startsAt!: string;
  @ApiProperty()
  durationMinutes!: number;
  @ApiProperty({ enum: statuses })
  status!: (typeof statuses)[number];
  @ApiProperty({ format: 'uuid' })
  changedBy!: string;
  @ApiProperty({ format: 'date-time' })
  createdAt!: string;
  @ApiProperty({ format: 'date-time' })
  updatedAt!: string;
}

export class ViewingPageDto {
  @ApiProperty({ type: [ViewingDto] })
  items!: ViewingDto[];
  @ApiProperty({ type: String, nullable: true })
  nextCursor!: string | null;
}
