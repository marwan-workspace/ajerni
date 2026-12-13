import { ApiProperty } from '@nestjs/swagger';

class ListingReferenceDto {
  @ApiProperty({ format: 'uuid' })
  id!: string;

  @ApiProperty()
  title!: string;

  @ApiProperty()
  city!: string;
}

class FalseListingSignalDto {
  @ApiProperty({ enum: ['same_photo_different_city'] })
  reason!: 'same_photo_different_city';

  @ApiProperty({ type: ListingReferenceDto })
  first!: ListingReferenceDto;

  @ApiProperty({ type: ListingReferenceDto })
  second!: ListingReferenceDto;
}

export class FalseListingSignalsDto {
  @ApiProperty({ type: [FalseListingSignalDto], maxItems: 20 })
  items!: FalseListingSignalDto[];
}
