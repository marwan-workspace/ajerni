import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import {
  IsDefined,
  IsIn,
  IsInt,
  IsOptional,
  IsUUID,
  Max,
  Min,
} from 'class-validator';

const coordinators = ['lessor', 'tenant'] as const;
type Coordinator = (typeof coordinators)[number];

export class AssignmentHistoryDto {
  @ApiPropertyOptional({ minimum: 1, maximum: 2147483647 })
  @Type(() => Number)
  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(2147483647)
  before?: number;
}

export class SetMaintenanceAssignmentDto {
  @ApiProperty({ enum: [...coordinators, 'unassigned'] })
  @IsDefined()
  @IsIn([...coordinators, 'unassigned'])
  coordinator!: Coordinator | 'unassigned';

  @ApiPropertyOptional({ format: 'uuid', nullable: true })
  @IsOptional()
  @IsUUID()
  expectedEventId?: string | null;
}

export class MaintenanceAssignmentEventDto {
  @ApiProperty({ format: 'uuid' }) id!: string;
  @ApiProperty({ enum: coordinators, nullable: true })
  coordinator!: Coordinator | null;
  @ApiProperty({ format: 'date-time' }) createdAt!: string;
}

export class MaintenanceAssignmentDto {
  @ApiProperty({ format: 'uuid' }) maintenanceId!: string;
  @ApiProperty() mayAssign!: boolean;
  @ApiProperty({ type: String, format: 'uuid', nullable: true })
  latestEventId!: string | null;
  @ApiProperty({ enum: coordinators, nullable: true })
  coordinator!: Coordinator | null;
  @ApiProperty({ type: [MaintenanceAssignmentEventDto] })
  events!: MaintenanceAssignmentEventDto[];
  @ApiProperty({ type: Number, nullable: true }) nextBefore!: number | null;
}
