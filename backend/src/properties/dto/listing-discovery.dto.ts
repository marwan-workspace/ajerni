import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import {
  ArrayMaxSize,
  ArrayUnique,
  IsArray,
  IsIn,
  IsInt,
  IsOptional,
  IsString,
  Length,
  Matches,
  Max,
  MaxLength,
  Min,
  ValidateIf,
} from 'class-validator';

export const listingPropertyTypes = [
  'apartment',
  'studio',
  'villa',
  'house',
  'duplex',
  'penthouse',
  'office',
  'commercial',
] as const;

export type ListingPropertyType = (typeof listingPropertyTypes)[number];

export const listingAmenities = [
  'parking',
  'elevator',
  'furnished',
  'balcony',
  'air_conditioning',
] as const;
const amenity = listingAmenities.join('|');
const amenitiesPattern = new RegExp(`^(?:${amenity})(?:,(?:${amenity})){0,4}$`);

export class ListingAreaFilterDto {
  @ApiPropertyOptional({ maxLength: 80 })
  @IsOptional()
  @IsString()
  @Length(1, 80)
  neighborhood?: string;

  @ApiPropertyOptional({
    description:
      'Comma-separated amenities. All requested amenities must match.',
  })
  @IsOptional()
  @Matches(amenitiesPattern)
  amenities?: string;

  @ApiPropertyOptional({ minimum: 2900, maximum: 3360 })
  @Type(() => Number)
  @IsOptional()
  @IsInt()
  @Min(2900)
  @Max(3360)
  centerLatitudeE2?: number;

  @ApiPropertyOptional({ minimum: 3480, maximum: 3960 })
  @Type(() => Number)
  @IsOptional()
  @IsInt()
  @Min(3480)
  @Max(3960)
  centerLongitudeE2?: number;

  @ApiPropertyOptional({ minimum: 1, maximum: 100 })
  @Type(() => Number)
  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(100)
  radiusKm?: number;
}

export class PublicListingPin {
  @ApiProperty({
    description:
      'Latitude in hundredths of a degree, snapped to a 0.02-degree grid',
  })
  latitudeE2!: number;

  @ApiProperty({
    description:
      'Longitude in hundredths of a degree, snapped to a 0.02-degree grid',
  })
  longitudeE2!: number;
}

export class OwnedListingDiscovery {
  @ApiPropertyOptional({ type: String, nullable: true, maxLength: 80 })
  @IsOptional()
  @IsString()
  @MaxLength(80)
  neighborhood?: string | null;

  @ApiProperty({ enum: listingAmenities, isArray: true, maxItems: 5 })
  @IsArray()
  @ArrayMaxSize(5)
  @ArrayUnique()
  @IsIn(listingAmenities, { each: true })
  amenities!: string[];

  @ApiPropertyOptional({
    type: Number,
    nullable: true,
    minimum: 2900,
    maximum: 3360,
  })
  @IsOptional()
  @IsInt()
  @Min(2900)
  @Max(3360)
  latitudeE2?: number | null;

  @ApiPropertyOptional({
    type: Number,
    nullable: true,
    minimum: 3480,
    maximum: 3960,
  })
  @IsOptional()
  @IsInt()
  @Min(3480)
  @Max(3960)
  longitudeE2?: number | null;
}

export class OwnedListingSpecs {
  @ApiPropertyOptional({
    type: Number,
    nullable: true,
    minimum: 0,
    maximum: 20,
    description: 'Optional bedroom count (0 for studio). Null clears the value.',
  })
  @IsOptional()
  @ValidateIf((_, value) => value !== null)
  @IsInt()
  @Min(0)
  @Max(20)
  bedrooms?: number | null;

  @ApiPropertyOptional({
    type: Number,
    nullable: true,
    minimum: 0,
    maximum: 20,
    description: 'Optional bathroom count. Null clears the value.',
  })
  @IsOptional()
  @ValidateIf((_, value) => value !== null)
  @IsInt()
  @Min(0)
  @Max(20)
  bathrooms?: number | null;

  @ApiPropertyOptional({
    type: Number,
    nullable: true,
    minimum: 10,
    maximum: 10000,
    description: 'Optional floor area in square meters. Null clears the value.',
  })
  @IsOptional()
  @ValidateIf((_, value) => value !== null)
  @IsInt()
  @Min(10)
  @Max(10000)
  areaSqm?: number | null;

  @ApiPropertyOptional({
    enum: listingPropertyTypes,
    nullable: true,
    description: 'Optional property type. Null clears the value.',
  })
  @IsOptional()
  @ValidateIf((_, value) => value !== null)
  @IsIn(listingPropertyTypes)
  propertyType?: ListingPropertyType | null;
}
