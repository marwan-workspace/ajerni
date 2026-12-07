import { ApiProperty } from '@nestjs/swagger';
import { IsIn } from 'class-validator';

export const listingPhotoBucket = 'listing-photo-quarantine';
export const listingPhotoTypes = ['image/jpeg', 'image/png'] as const;
export const listingPhotoStates = [
  'reserved',
  'expired',
  'closed',
  'quarantined',
] as const;

export class ReserveListingPhotoDto {
  @ApiProperty({ enum: listingPhotoTypes })
  @IsIn(listingPhotoTypes)
  contentType!: (typeof listingPhotoTypes)[number];
}

export class ListingPhotoReceiptDto {
  @ApiProperty({ format: 'uuid' })
  id!: string;

  @ApiProperty({ format: 'uuid' })
  propertyId!: string;

  @ApiProperty({ enum: [listingPhotoBucket] })
  bucket!: typeof listingPhotoBucket;

  @ApiProperty({
    description: 'Object key for an authenticated standard upload',
  })
  objectPath!: string;

  @ApiProperty({ enum: listingPhotoTypes })
  contentType!: (typeof listingPhotoTypes)[number];

  @ApiProperty({ format: 'date-time' })
  expiresAt!: string;

  @ApiProperty({ enum: listingPhotoStates })
  status!: (typeof listingPhotoStates)[number];
}
