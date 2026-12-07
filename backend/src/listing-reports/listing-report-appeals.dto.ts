import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  IsIn,
  IsOptional,
  IsString,
  Matches,
  MaxLength,
} from 'class-validator';
import { UuidPageDto } from '../http/paging.dto';
import { reportReasons } from './listing-reports.dto';

const decisions = ['dismissal_confirmed', 'escalated'] as const;
const statuses = ['submitted', ...decisions] as const;

export class SubmitListingReportAppealDto {
  @ApiProperty({ minLength: 1, maxLength: 1000 })
  @IsString()
  @Matches(/\S/)
  @MaxLength(1000)
  grounds!: string;
}

export class DecideListingReportAppealDto {
  @ApiProperty({ enum: decisions })
  @IsIn(decisions)
  decision!: (typeof decisions)[number];

  @ApiProperty({ minLength: 1, maxLength: 500 })
  @IsString()
  @Matches(/\S/)
  @MaxLength(500)
  rationale!: string;
}

export class ListingReportAppealQueueQueryDto extends UuidPageDto {
  @ApiPropertyOptional({ enum: statuses, default: 'submitted' })
  @IsOptional()
  @IsIn(statuses)
  status?: (typeof statuses)[number];
}

export class ListingReportAppealDto {
  @ApiProperty({ format: 'uuid' })
  reportId!: string;

  @ApiProperty({ enum: statuses })
  status!: (typeof statuses)[number];

  @ApiProperty({ format: 'date-time' })
  createdAt!: string;

  @ApiProperty({ format: 'date-time' })
  updatedAt!: string;
}

export class ListingReportAppealQueueItemDto extends ListingReportAppealDto {
  @ApiProperty({ format: 'uuid' })
  propertyId!: string;

  @ApiProperty({ enum: reportReasons })
  reportReason!: (typeof reportReasons)[number];

  @ApiProperty({ type: String, nullable: true })
  reportDetails!: string | null;

  @ApiProperty()
  grounds!: string;

  @ApiProperty()
  dismissalRationale!: string;

  @ApiProperty({ type: String, format: 'uuid', nullable: true })
  reviewedBy!: string | null;

  @ApiProperty({ type: String, nullable: true })
  rationale!: string | null;

  @ApiProperty({ type: String, format: 'date-time', nullable: true })
  reviewedAt!: string | null;
}

export class ListingReportAppealQueuePageDto {
  @ApiProperty({ type: [ListingReportAppealQueueItemDto] })
  items!: ListingReportAppealQueueItemDto[];

  @ApiProperty({ type: String, format: 'uuid', nullable: true })
  nextCursor!: string | null;
}
