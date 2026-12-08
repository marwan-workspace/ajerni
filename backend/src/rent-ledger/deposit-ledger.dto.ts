import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import {
  IsIn,
  IsInt,
  IsOptional,
  IsString,
  IsUUID,
  Matches,
  Max,
  MaxLength,
  Min,
} from 'class-validator';

const actions = [
  'propose_hold',
  'confirm_hold',
  'dispute_hold',
  'propose_settlement',
  'confirm_settlement',
  'dispute_settlement',
] as const;
const states = [
  'empty',
  'hold_pending',
  'held',
  'hold_disputed',
  'settlement_pending',
  'returned',
  'deducted',
  'settlement_disputed',
] as const;
const jod = /^(?:0|[1-9]\d{0,9})(?:\.\d{1,3})?$/;

export class DepositHistoryQueryDto {
  @ApiPropertyOptional({ minimum: 1, maximum: 2147483647 })
  @Type(() => Number)
  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(2147483647)
  before?: number;
}

export class RecordDepositDto {
  @ApiProperty({ enum: actions })
  @IsIn(actions)
  action!: (typeof actions)[number];

  @ApiPropertyOptional({ format: 'uuid', nullable: true })
  @IsOptional()
  @IsUUID()
  expectedEventId?: string | null;

  @ApiPropertyOptional({
    type: String,
    pattern: jod.source,
    example: '345.125',
  })
  @IsOptional()
  @Matches(jod)
  amountJod?: string;

  @ApiPropertyOptional({ maxLength: 500 })
  @IsOptional()
  @IsString()
  @MaxLength(500)
  note?: string;
}

export class DepositAmountsDto {
  @ApiProperty({ type: String, nullable: true, example: '350.125' })
  amountJod!: string | null;

  @ApiProperty({ type: String, nullable: true, example: '325.100' })
  returnJod!: string | null;

  @ApiProperty({ enum: states })
  state!: (typeof states)[number];
}

export class DepositEventDto extends DepositAmountsDto {
  @ApiProperty({ format: 'uuid' }) id!: string;
  @ApiProperty({ enum: actions }) action!: RecordDepositDto['action'];
  @ApiProperty({ enum: ['lessor', 'tenant'] }) actor!: 'lessor' | 'tenant';
  @ApiProperty({ type: String, nullable: true }) note!: string | null;
  @ApiProperty({ format: 'date-time' }) createdAt!: string;
}

export class DepositLedgerDto extends DepositAmountsDto {
  @ApiProperty({ format: 'uuid' }) contractId!: string;
  @ApiProperty({ enum: ['simulated'] }) mode!: 'simulated';
  @ApiProperty({ enum: ['JOD'] }) currency!: 'JOD';
  @ApiProperty({ type: String, format: 'uuid', nullable: true })
  latestEventId!: string | null;

  @ApiProperty({ enum: actions, isArray: true })
  actions!: RecordDepositDto['action'][];

  @ApiProperty({ type: [DepositEventDto] }) events!: DepositEventDto[];
  @ApiProperty({ type: Number, nullable: true }) nextBefore!: number | null;
}
