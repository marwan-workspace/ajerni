import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  IsDateString,
  IsIn,
  IsOptional,
  IsString,
  IsUUID,
  Matches,
  MaxLength,
} from 'class-validator';
import { UuidPageDto } from '../http/paging.dto';

const priorities = ['routine', 'urgent'] as const;
const transitions = ['acknowledged', 'scheduled', 'completed'] as const;
const statuses = ['submitted', ...transitions] as const;

export class MaintenanceQuery extends UuidPageDto {
  @ApiProperty({ format: 'uuid' })
  @IsUUID()
  contractId!: string;
}

export class SubmitMaintenance {
  @ApiProperty({ format: 'uuid' })
  @IsUUID()
  contractId!: string;

  @ApiProperty({ minLength: 1, maxLength: 120 })
  @IsString()
  @Matches(/\S/)
  @MaxLength(120)
  title!: string;

  @ApiProperty({ minLength: 1, maxLength: 2000 })
  @IsString()
  @Matches(/\S/)
  @MaxLength(2000)
  description!: string;

  @ApiProperty({ enum: priorities })
  @IsIn(priorities)
  priority!: (typeof priorities)[number];
}

export class AdvanceMaintenance {
  @ApiProperty({ enum: transitions })
  @IsIn(transitions)
  status!: (typeof transitions)[number];

  @ApiPropertyOptional({
    type: String,
    format: 'date-time',
    nullable: true,
    description: 'Required for scheduled. Use an explicit UTC offset.',
  })
  @IsOptional()
  @Matches(
    /^(?!0000)\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,3})?(?:Z|[+-]\d{2}:\d{2})$/,
  )
  @IsDateString({ strict: true, strictSeparator: true })
  scheduledFor?: string | null;

  @ApiPropertyOptional({ type: String, maxLength: 1000, nullable: true })
  @IsOptional()
  @IsString()
  @MaxLength(1000)
  note?: string | null;
}

export class MaintenanceSummary {
  @ApiProperty({ format: 'uuid' }) id!: string;
  @ApiProperty({ format: 'uuid' }) contractId!: string;
  @ApiProperty({ format: 'uuid' }) reportedBy!: string;
  @ApiProperty() title!: string;
  @ApiProperty({ enum: priorities }) priority!: SubmitMaintenance['priority'];
  @ApiProperty({ enum: statuses }) status!: (typeof statuses)[number];
  @ApiProperty({ type: String, format: 'date-time', nullable: true })
  scheduledFor!: string | null;
  @ApiProperty({ format: 'date-time' }) createdAt!: string;
  @ApiProperty({ format: 'date-time' }) updatedAt!: string;
}

export class MaintenanceEvent {
  @ApiProperty({ format: 'uuid' }) id!: string;
  @ApiProperty({ format: 'uuid' }) actorId!: string;
  @ApiProperty({ minimum: 1, maximum: 4 }) sequence!: number;
  @ApiProperty({ enum: statuses }) status!: MaintenanceSummary['status'];
  @ApiProperty({ type: String, nullable: true }) note!: string | null;
  @ApiProperty({ type: String, format: 'date-time', nullable: true })
  scheduledFor!: string | null;
  @ApiProperty({ format: 'date-time' }) createdAt!: string;
}

export class MaintenanceDetail extends MaintenanceSummary {
  @ApiProperty() description!: string;
  @ApiProperty({ type: [MaintenanceEvent] }) events!: MaintenanceEvent[];
}

export class MaintenancePage {
  @ApiProperty({ type: [MaintenanceSummary] }) items!: MaintenanceSummary[];
  @ApiProperty({ type: String, format: 'uuid', nullable: true }) nextCursor!:
    string | null;
}
