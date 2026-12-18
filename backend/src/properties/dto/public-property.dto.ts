import { BadRequestException } from '@nestjs/common';
import {
  ApiProperty,
  ApiPropertyOptional,
  IntersectionType,
} from '@nestjs/swagger';
import { IsIn, IsOptional, IsString, Length, Matches } from 'class-validator';
import { jodFils, salePattern as pricePattern } from '../../http/jod';
import { UuidPageDto } from '../../http/paging.dto';
import {
  ListingAreaFilterDto,
  PublicListingPin,
  listingAmenities,
} from './listing-discovery.dto';

export class PropertySearchFiltersDto {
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

export class ListPropertiesQuery extends IntersectionType(
  UuidPageDto,
  PropertySearchFiltersDto,
  ListingAreaFilterDto,
) {}

export function validatePropertySearchBounds(query: PropertySearchFiltersDto) {
  const min = query.minPriceJod ?? undefined;
  const max = query.maxPriceJod ?? undefined;
  if (!query.purpose && (min !== undefined || max !== undefined)) {
    throw new BadRequestException('A price range requires a listing purpose');
  }
  if (min !== undefined && max !== undefined && jodFils(min) > jodFils(max)) {
    throw new BadRequestException('The price range is inverted');
  }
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

  @ApiPropertyOptional()
  neighborhood?: string;

  @ApiPropertyOptional({ enum: listingAmenities, isArray: true })
  amenities?: string[];

  @ApiPropertyOptional({
    format: 'uuid',
    description: 'First processed public gallery photo, when available',
  })
  coverPhotoId?: string;

  @ApiPropertyOptional({ type: PublicListingPin })
  mapPin?: PublicListingPin;
}

export class PropertyPage {
  @ApiProperty({ type: [PublicProperty] })
  items!: PublicProperty[];

  @ApiProperty({ type: String, format: 'uuid', nullable: true })
  nextCursor!: string | null;
}
