import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  IsIn,
  IsOptional,
  IsString,
  IsUUID,
  MaxLength,
  MinLength,
} from 'class-validator';
import { UuidPageDto } from '../http/paging.dto';

const kinds = ['account', 'message'] as const;
const reasons = ['suspected_fraud', 'inappropriate_content', 'other'] as const;
const outcomes = ['dismissed', 'escalated'] as const;
const states = ['submitted', ...outcomes] as const;

export class SubmitConversationReportDto {
  @ApiProperty({ format: 'uuid' })
  @IsUUID()
  conversationId!: string;

  @ApiProperty({ enum: kinds })
  @IsIn(kinds)
  kind!: (typeof kinds)[number];

  @ApiPropertyOptional({ format: 'uuid' })
  @IsOptional()
  @IsUUID()
  messageId?: string;

  @ApiProperty({ enum: reasons })
  @IsIn(reasons)
  reason!: (typeof reasons)[number];

  @ApiPropertyOptional({ maxLength: 1000 })
  @IsOptional()
  @IsString()
  @MaxLength(1000)
  details?: string;
}

export class ConversationReportQuery extends UuidPageDto {
  @ApiPropertyOptional({ enum: states })
  @IsOptional()
  @IsIn(states)
  status?: (typeof states)[number];
}

export class DecideConversationReportDto {
  @ApiProperty({ enum: outcomes })
  @IsIn(outcomes)
  decision!: (typeof outcomes)[number];

  @ApiProperty({ minLength: 1, maxLength: 500 })
  @IsString()
  @MinLength(1)
  @MaxLength(500)
  rationale!: string;
}

export class ConversationReportReceipt {
  @ApiProperty({ format: 'uuid' })
  id!: string;
}

export class ConversationReportDto extends ConversationReportReceipt {
  @ApiProperty({ enum: kinds })
  kind!: (typeof kinds)[number];

  @ApiProperty({ enum: reasons })
  reason!: (typeof reasons)[number];

  @ApiProperty({ enum: states })
  status!: (typeof states)[number];

  @ApiProperty({ format: 'date-time' })
  createdAt!: string;

  @ApiPropertyOptional({
    type: String,
    description: 'Reporter details for assigned reviewers only.',
  })
  details?: string;

  @ApiPropertyOptional({
    type: String,
    description: 'Reported message for assigned reviewers only.',
  })
  evidence?: string;

  @ApiPropertyOptional({
    type: String,
    description: 'Staff audit rationale for assigned reviewers only.',
  })
  rationale?: string;

  @ApiPropertyOptional({
    format: 'uuid',
    description: 'Reported account identifier for assigned reviewers only.',
  })
  subjectId?: string;
}

export class ConversationReportPage {
  @ApiProperty({ type: [ConversationReportDto] })
  items!: ConversationReportDto[];

  @ApiProperty({ type: String, nullable: true })
  nextCursor!: string | null;
}

export class ConversationReportAccess {
  @ApiProperty()
  allowed!: boolean;
}
