import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { IsIn, IsOptional, IsString, MaxLength } from 'class-validator';

const decisions = ['acknowledged', 'disagreed'] as const;

export class RespondToInspectionDto {
  @ApiProperty({ enum: decisions })
  @IsIn(decisions)
  decision!: (typeof decisions)[number];

  @ApiPropertyOptional({
    type: String,
    nullable: true,
    maxLength: 1000,
    description: 'An explanation is required when disagreeing.',
  })
  @IsOptional()
  @IsString()
  @MaxLength(1000)
  note?: string | null;
}

export class InspectionResponseDto {
  @ApiProperty({ enum: decisions })
  decision!: (typeof decisions)[number];

  @ApiProperty({ type: String, nullable: true })
  note!: string | null;

  @ApiProperty({ format: 'date-time' })
  recordedAt!: string;
}

export class InspectionReviewDto {
  @ApiProperty()
  mayRespond!: boolean;

  @ApiProperty({ type: InspectionResponseDto, nullable: true })
  response!: InspectionResponseDto | null;
}
