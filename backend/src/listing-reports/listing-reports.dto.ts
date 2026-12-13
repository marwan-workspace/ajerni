import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  IsIn,
  IsOptional,
  IsString,
  IsUUID,
  Matches,
  MaxLength,
} from 'class-validator';
import { UuidPageDto } from '../http/paging.dto';

export const reportReasons = [
  'suspected_fraud',
  'misleading_information',
  'inappropriate_content',
  'other',
] as const;
const decisions = ['dismissed', 'escalated'] as const;
const statuses = ['submitted', ...decisions] as const;

export class SubmitListingReportDto {
  @ApiProperty({ format: 'uuid' })
  @IsUUID()
  propertyId!: string;

  @ApiProperty({ enum: reportReasons })
  @IsIn(reportReasons)
  reason!: (typeof reportReasons)[number];

  @ApiPropertyOptional({ type: String, nullable: true, maxLength: 1000 })
  @IsOptional()
  @IsString()
  @MaxLength(1000)
  details?: string | null;
}

export class ReviewListingReportDto {
  @ApiProperty({ enum: decisions })
  @IsIn(decisions)
  decision!: (typeof decisions)[number];

  @ApiProperty({ minLength: 1, maxLength: 500 })
  @IsString()
  @Matches(/\S/)
  @MaxLength(500)
  rationale!: string;
}

export class ListingReportQueueQueryDto extends UuidPageDto {
  @ApiPropertyOptional({ enum: statuses, default: 'submitted' })
  @IsOptional()
  @IsIn(statuses)
  status?: (typeof statuses)[number];
}

export class ListingReportDto {
  @ApiProperty({ format: 'uuid' })
  id!: string;

  @ApiProperty({ format: 'uuid' })
  propertyId!: string;

  @ApiProperty({ enum: reportReasons })
  reason!: SubmitListingReportDto['reason'];

  @ApiProperty({ enum: statuses })
  status!: (typeof statuses)[number];

  @ApiProperty({ format: 'date-time' })
  createdAt!: string;

  @ApiProperty({ format: 'date-time' })
  updatedAt!: string;
}

export class ListingReportQueueItemDto extends ListingReportDto {
  @ApiProperty({ type: String, nullable: true })
  details!: string | null;

  @ApiProperty({ type: String, format: 'uuid', nullable: true })
  reviewedBy!: string | null;

  @ApiProperty({ type: String, nullable: true })
  rationale!: string | null;

  @ApiProperty({ type: String, format: 'date-time', nullable: true })
  reviewedAt!: string | null;
}

export class ListingReportPageDto {
  @ApiProperty({ type: [ListingReportDto] })
  items!: ListingReportDto[];

  @ApiProperty({ type: String, format: 'uuid', nullable: true })
  nextCursor!: string | null;
}

export class ListingReportQueuePageDto {
  @ApiProperty({ type: [ListingReportQueueItemDto] })
  items!: ListingReportQueueItemDto[];

  @ApiProperty({ type: String, format: 'uuid', nullable: true })
  nextCursor!: string | null;
}

export class ListingModerationAccessDto {
  @ApiProperty()
  allowed!: boolean;
}
