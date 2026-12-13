import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { IsIn, IsOptional, IsString, MaxLength } from 'class-validator';

const decisions = ['approved', 'changes_requested'] as const;

export class RecordVersionReviewDto {
  @ApiProperty({ enum: decisions })
  @IsIn(decisions)
  decision!: (typeof decisions)[number];

  @ApiPropertyOptional({ type: String, nullable: true, maxLength: 1000 })
  @IsOptional()
  @IsString()
  @MaxLength(1000)
  note?: string | null;
}

export class VersionReviewDto {
  @ApiProperty({ format: 'uuid' })
  id!: string;
  @ApiProperty({ format: 'uuid' })
  versionId!: string;
  @ApiProperty({ format: 'uuid' })
  reviewerId!: string;
  @ApiProperty({ enum: decisions })
  decision!: (typeof decisions)[number];
  @ApiProperty({ type: String, nullable: true })
  note!: string | null;
  @ApiProperty({ format: 'date-time' })
  createdAt!: string;
}

const states = [
  'awaiting_review',
  'one_approved',
  'both_approved',
  'changes_requested',
] as const;
export class FrozenReviewCopyDto {
  @ApiProperty({ pattern: '^[0-9a-f]{64}$' })
  sha256!: string;

  @ApiProperty({ format: 'date-time' })
  frozenAt!: string;
}

export class VersionReviewsDto {
  @ApiProperty({ enum: states })
  state!: (typeof states)[number];
  @ApiProperty({ type: [VersionReviewDto] })
  reviews!: VersionReviewDto[];
  @ApiProperty({ type: FrozenReviewCopyDto, nullable: true })
  frozenReviewCopy!: FrozenReviewCopyDto | null;
}
