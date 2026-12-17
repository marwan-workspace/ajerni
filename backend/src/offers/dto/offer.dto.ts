import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  IsDateString,
  IsInt,
  IsOptional,
  IsString,
  IsUUID,
  Matches,
  Max,
  MaxLength,
  Min,
} from 'class-validator';
import { Type } from 'class-transformer';
import { positiveRentPattern } from '../../http/jod';

export class OfferTermsDto {
  @ApiProperty({
    example: '350.250',
    description:
      'Positive monthly rent in JOD with up to three fractional digits',
    pattern: positiveRentPattern.source,
  })
  @Matches(positiveRentPattern)
  monthlyRentJod!: string;

  @ApiProperty({ format: 'date' })
  @Matches(/^(?!0000)\d{4}-\d{2}-\d{2}$/)
  @IsDateString({ strict: true })
  startsOn!: string;

  @ApiPropertyOptional({ type: String, format: 'date', nullable: true })
  @IsOptional()
  @Matches(/^(?!0000)\d{4}-\d{2}-\d{2}$/)
  @IsDateString({ strict: true })
  endsOn?: string | null;

  @ApiPropertyOptional({ type: String, maxLength: 2000, nullable: true })
  @IsOptional()
  @IsString()
  @MaxLength(2000)
  notes?: string | null;
}

export class CreateOfferDto extends OfferTermsDto {
  @ApiProperty({ format: 'uuid' })
  @IsUUID()
  propertyId!: string;
}

export class CounterOfferDto extends OfferTermsDto {
  @ApiProperty({ minimum: 1 })
  @IsInt()
  @Min(1)
  @Max(2_147_483_647)
  expectedRevision!: number;
}

export class DecideOfferDto {
  @ApiProperty({ minimum: 1 })
  @IsInt()
  @Min(1)
  @Max(2_147_483_647)
  expectedRevision!: number;
}

export class ListOffersQueryDto {
  @ApiPropertyOptional({ minimum: 1, maximum: 50, default: 20 })
  @Type(() => Number)
  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(50)
  limit?: number;

  @ApiPropertyOptional({ format: 'uuid' })
  @IsOptional()
  @IsUUID()
  cursor?: string;
}

export const offerStatuses = [
  'pending',
  'countered',
  'accepted',
  'rejected',
  'cancelled',
] as const;

export class OfferCommandDto {
  @ApiProperty({ format: 'uuid' })
  id!: string;

  @ApiProperty({ enum: offerStatuses })
  status!: (typeof offerStatuses)[number];

  @ApiProperty()
  revision!: number;

  @ApiProperty({ type: Number, nullable: true })
  acceptedRevision!: number | null;
}

export class OfferSummaryDto extends OfferCommandDto {
  @ApiProperty({ format: 'uuid' })
  propertyId!: string;

  @ApiProperty({ format: 'uuid' })
  bidderId!: string;

  @ApiProperty({ format: 'uuid' })
  lessorId!: string;
}

export class OfferRevisionDto extends OfferTermsDto {
  @ApiProperty()
  revision!: number;

  @ApiProperty({ format: 'uuid' })
  proposerId!: string;

  @ApiProperty({ format: 'date-time' })
  createdAt!: string;
}

export class OfferDetailDto extends OfferSummaryDto {
  @ApiProperty({ type: [OfferRevisionDto] })
  revisions!: OfferRevisionDto[];
}

export class OfferPageDto {
  @ApiProperty({ type: [OfferSummaryDto] })
  items!: OfferSummaryDto[];

  @ApiProperty({ type: String, format: 'uuid', nullable: true })
  nextCursor!: string | null;
}
