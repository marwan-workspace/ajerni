import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { IsIn, IsOptional } from 'class-validator';

export class PhotoReviewQuery {
  @ApiPropertyOptional({ enum: ['gallery'], description: 'Include multiple distinct photos shared across listings in the same city.' })
  @IsOptional()
  @IsIn(['gallery'])
  include?: 'gallery';
}

class ListingReferenceDto {
  @ApiProperty({ format: 'uuid' })
  id!: string;

  @ApiProperty()
  title!: string;

  @ApiProperty()
  city!: string;
}

class FalseListingSignalDto {
  @ApiProperty({ enum: ['same_photo_different_city', 'shared_gallery', 'similar_photos'] })
  reason!: 'same_photo_different_city' | 'shared_gallery' | 'similar_photos';

  @ApiProperty({ type: ListingReferenceDto })
  first!: ListingReferenceDto;

  @ApiProperty({ type: ListingReferenceDto })
  second!: ListingReferenceDto;
}

export class FalseListingSignalsDto {
  @ApiProperty({ type: [FalseListingSignalDto], maxItems: 20 })
  items!: FalseListingSignalDto[];
}
