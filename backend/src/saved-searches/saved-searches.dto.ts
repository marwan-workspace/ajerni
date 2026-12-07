import { ApiProperty } from '@nestjs/swagger';
import { IsBoolean, IsString, Length, Matches } from 'class-validator';
import { PropertySearchFiltersDto } from '../properties/dto/public-property.dto';

export class SaveSearchDto extends PropertySearchFiltersDto {
  @ApiProperty({ minLength: 1, maxLength: 70 })
  @IsString()
  @Length(1, 70)
  @Matches(/\S/)
  name!: string;
}

export class SavedSearchDto {
  @ApiProperty({ format: 'uuid' })
  id!: string;

  @ApiProperty()
  name!: string;

  @ApiProperty({ type: String, nullable: true })
  city!: string | null;

  @ApiProperty({ enum: ['rent', 'sale'], nullable: true })
  purpose!: 'rent' | 'sale' | null;

  @ApiProperty({ type: String, nullable: true })
  minPriceJod!: string | null;

  @ApiProperty({ type: String, nullable: true })
  maxPriceJod!: string | null;

  @ApiProperty()
  alertsEnabled!: boolean;
}

export class SetSavedSearchAlertsDto {
  @ApiProperty()
  @IsBoolean()
  enabled!: boolean;
}

export class SavedSearchPageDto {
  @ApiProperty({ type: [SavedSearchDto] })
  items!: SavedSearchDto[];

  @ApiProperty({ type: String, nullable: true, format: 'uuid' })
  nextCursor!: string | null;
}
