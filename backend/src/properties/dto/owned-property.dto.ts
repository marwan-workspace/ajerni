import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { IsIn, IsOptional } from 'class-validator';
import { UuidPageDto } from '../../http/paging.dto';
import { PublicProperty } from './public-property.dto';

const statuses = [
  'draft',
  'available',
  'reserved',
  'rented',
  'sold',
  'archived',
] as const;

export class OwnedPropertiesQuery extends UuidPageDto {
  @ApiPropertyOptional({ enum: statuses })
  @IsOptional()
  @IsIn(statuses)
  status?: (typeof statuses)[number];
}

export class OwnedProperty extends PublicProperty {
  @ApiProperty({ enum: statuses })
  status!: (typeof statuses)[number];

  @ApiProperty()
  addressLine!: string;
}

export class OwnedPropertyPage {
  @ApiProperty({ type: [OwnedProperty] })
  items!: OwnedProperty[];

  @ApiProperty({ type: String, format: 'uuid', nullable: true })
  nextCursor!: string | null;
}
