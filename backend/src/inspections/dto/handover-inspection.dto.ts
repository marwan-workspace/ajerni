import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import {
  ArrayMaxSize,
  ArrayMinSize,
  IsArray,
  IsIn,
  IsObject,
  IsOptional,
  IsString,
  IsUUID,
  Matches,
  MaxLength,
  ValidateNested,
} from 'class-validator';
import { UuidPageDto } from '../../http/paging.dto';

const inspectionTypes = ['check_in', 'check_out', 'routine'] as const;
const findingConditions = ['good', 'wear', 'damage', 'not_checked'] as const;

export class InspectionFindingInputDto {
  @ApiProperty({ maxLength: 80 })
  @IsString()
  @Matches(/\S/)
  @MaxLength(80)
  room!: string;

  @ApiProperty({ maxLength: 120 })
  @IsString()
  @Matches(/\S/)
  @MaxLength(120)
  item!: string;

  @ApiProperty({ enum: findingConditions })
  @IsIn(findingConditions)
  condition!: (typeof findingConditions)[number];

  @ApiPropertyOptional({ type: String, maxLength: 1000, nullable: true })
  @IsOptional()
  @IsString()
  @MaxLength(1000)
  note?: string | null;
}

export class SubmitInspectionDto {
  @ApiProperty({ format: 'uuid' })
  @IsUUID()
  contractId!: string;

  @ApiProperty({ enum: inspectionTypes })
  @IsIn(inspectionTypes)
  type!: (typeof inspectionTypes)[number];

  @ApiPropertyOptional({ type: String, maxLength: 2000, nullable: true })
  @IsOptional()
  @IsString()
  @MaxLength(2000)
  summaryNotes?: string | null;

  @ApiProperty({ type: [InspectionFindingInputDto], minItems: 1, maxItems: 50 })
  @IsArray()
  @ArrayMinSize(1)
  @ArrayMaxSize(50)
  @IsObject({ each: true })
  @ValidateNested({ each: true })
  @Type(() => InspectionFindingInputDto)
  findings!: InspectionFindingInputDto[];
}

export class InspectionListQueryDto extends UuidPageDto {
  @ApiProperty({ format: 'uuid' })
  @IsUUID()
  contractId!: string;
}

export class InspectionSummaryDto {
  @ApiProperty({ format: 'uuid' })
  id!: string;
  @ApiProperty({ format: 'uuid' })
  contractId!: string;
  @ApiProperty({ format: 'uuid' })
  inspectorId!: string;
  @ApiProperty({ enum: inspectionTypes })
  type!: (typeof inspectionTypes)[number];
  @ApiProperty({ format: 'date-time' })
  submittedAt!: string;
}

export class InspectionFindingDto {
  @ApiProperty()
  room!: string;
  @ApiProperty()
  item!: string;
  @ApiProperty({ enum: findingConditions })
  condition!: (typeof findingConditions)[number];
  @ApiProperty({ type: String, maxLength: 1000, nullable: true })
  note!: string | null;

  @ApiProperty({ minimum: 1, maximum: 50 })
  position!: number;
}

export class InspectionDetailDto extends InspectionSummaryDto {
  @ApiProperty({ type: String, nullable: true })
  summaryNotes!: string | null;

  @ApiProperty({ type: [InspectionFindingDto] })
  findings!: InspectionFindingDto[];
}

export class InspectionPageDto {
  @ApiProperty({ type: [InspectionSummaryDto] })
  items!: InspectionSummaryDto[];
  @ApiProperty({ type: String, nullable: true })
  nextCursor!: string | null;
}
