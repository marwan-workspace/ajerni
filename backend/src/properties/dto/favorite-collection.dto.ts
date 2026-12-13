import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  IsOptional,
  IsString,
  IsUUID,
  Matches,
  MaxLength,
} from 'class-validator';

export class FavoriteCollectionQuery {
  @ApiPropertyOptional({ format: 'uuid' })
  @IsOptional()
  @IsUUID()
  propertyId?: string;
}

export class FavoriteCollectionName {
  @ApiProperty({ minLength: 1, maxLength: 60 })
  @IsString()
  @Matches(/\S/)
  @MaxLength(60)
  name!: string;
}

export class FavoriteCollection {
  @ApiProperty({ format: 'uuid' })
  id!: string;

  @ApiProperty()
  name!: string;

  @ApiProperty({ minimum: 0 })
  listingCount!: number;

  @ApiProperty()
  containsListing!: boolean;
}

export class FavoriteCollections {
  @ApiProperty({ type: [FavoriteCollection] })
  items!: FavoriteCollection[];
}
