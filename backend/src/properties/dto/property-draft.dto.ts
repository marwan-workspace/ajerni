import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  IsIn,
  IsOptional,
  IsString,
  Length,
  Matches,
  MaxLength,
} from 'class-validator';
import { PublicProperty } from './public-property.dto';

const purposes = ['rent', 'sale', 'both'] as const;
const rentPattern = /^(?:0|[1-9]\d{0,9})(?:\.\d{1,2}0?)?$/;
const salePattern = /^(?:0|[1-9]\d{0,11})(?:\.\d{1,2}0?)?$/;

export class SavePropertyDraft {
  @ApiProperty({ minLength: 1, maxLength: 200 })
  @IsString()
  @Length(1, 200)
  @Matches(/\S/)
  title!: string;

  @ApiPropertyOptional({ type: String, nullable: true, maxLength: 4000 })
  @IsOptional()
  @IsString()
  @MaxLength(4000)
  description?: string | null;

  @ApiProperty({ minLength: 1, maxLength: 100 })
  @IsString()
  @Length(1, 100)
  @Matches(/\S/)
  city!: string;

  @ApiProperty({ minLength: 1, maxLength: 500, writeOnly: true })
  @IsString()
  @Length(1, 500)
  @Matches(/\S/)
  addressLine!: string;

  @ApiProperty({ enum: purposes })
  @IsIn(purposes)
  listingPurpose!: (typeof purposes)[number];

  @ApiPropertyOptional({
    type: String,
    nullable: true,
    example: '350.250',
    pattern: rentPattern.source,
    description:
      'Monthly JOD. Required for rent and both. Two fractional digits plus optional trailing zero.',
  })
  @IsOptional()
  @IsString()
  @Matches(rentPattern)
  monthlyRentJod?: string | null;

  @ApiPropertyOptional({
    type: String,
    nullable: true,
    example: '85000.000',
    pattern: salePattern.source,
    description:
      'Sale price in JOD. Required for sale and both. Two fractional digits plus optional trailing zero.',
  })
  @IsOptional()
  @IsString()
  @Matches(salePattern)
  salePriceJod?: string | null;
}

export class PropertyDraft extends PublicProperty {
  @ApiProperty({ enum: ['draft'] })
  status!: 'draft';
}
