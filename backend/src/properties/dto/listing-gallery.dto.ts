import { ApiProperty } from '@nestjs/swagger';
import {
  ArrayMaxSize,
  ArrayUnique,
  IsArray,
  IsString,
  IsUUID,
  MaxLength,
} from 'class-validator';

export class ListingPhotoDto {
  @ApiProperty({ format: 'uuid' })
  id!: string;

  @ApiProperty({
    minimum: 1,
    maximum: 8,
    description: 'The first photo is the cover',
  })
  position!: number;

  @ApiProperty({ maxLength: 140 })
  caption!: string;
}

export class ListingGalleryDto {
  @ApiProperty({ type: [ListingPhotoDto] })
  items!: ListingPhotoDto[];
}

export class ListingPhotoCaptionDto {
  @ApiProperty({ maxLength: 140 })
  @IsString()
  @MaxLength(140)
  caption!: string;
}

export class ListingPhotoOrderDto {
  @ApiProperty({
    type: 'array',
    items: { type: 'string', format: 'uuid' },
    maxItems: 8,
  })
  @IsArray()
  @ArrayUnique()
  @ArrayMaxSize(8)
  @IsUUID('all', { each: true })
  ids!: string[];
}
