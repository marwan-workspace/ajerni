import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import {
  IsInt,
  IsIn,
  IsOptional,
  IsString,
  IsUUID,
  Length,
  Matches,
  Max,
  Min,
} from 'class-validator';

const pricePattern = /^(?:0|[1-9]\d{0,11})(?:\.\d{1,2}0?)?$/;

export class ListPropertiesQuery {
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

  @ApiPropertyOptional({ maxLength: 100 })
  @IsOptional()
  @IsString()
  @Length(1, 100)
  city?: string;

  @ApiPropertyOptional({
    enum: ['rent', 'sale'],
    description:
      'Selects monthly rental or sale price. Includes listings supporting both purposes.',
  })
  @IsOptional()
  @IsIn(['rent', 'sale'])
  purpose?: 'rent' | 'sale';

  @ApiPropertyOptional({
    type: String,
    pattern: pricePattern.source,
    description: 'Inclusive JOD lower bound. Requires purpose.',
  })
  @IsOptional()
  @Matches(pricePattern)
  minPriceJod?: string;

  @ApiPropertyOptional({
    type: String,
    pattern: pricePattern.source,
    description: 'Inclusive JOD upper bound. Requires purpose.',
  })
  @IsOptional()
  @Matches(pricePattern)
  maxPriceJod?: string;
}

export class JodPrice {
  @ApiProperty({ type: String, example: '350.250' })
  amount!: string;

  @ApiProperty({ enum: ['JOD'] })
  currency!: 'JOD';
}

export class PublicProperty {
  @ApiProperty({ format: 'uuid' })
  id!: string;

  @ApiProperty()
  title!: string;

  @ApiProperty({ type: String, nullable: true })
  description!: string | null;

  @ApiProperty()
  city!: string;

  @ApiProperty({ enum: ['rent', 'sale', 'both'] })
  listingPurpose!: 'rent' | 'sale' | 'both';

  @ApiProperty({ type: JodPrice, nullable: true })
  monthlyRent!: JodPrice | null;

  @ApiProperty({ type: JodPrice, nullable: true })
  salePrice!: JodPrice | null;
}

export class PropertyPage {
  @ApiProperty({ type: [PublicProperty] })
  items!: PublicProperty[];

  @ApiProperty({ type: String, format: 'uuid', nullable: true })
  nextCursor!: string | null;
}
