import { ApiProperty } from '@nestjs/swagger';
import { IsDateString, IsUUID, Matches } from 'class-validator';
import { UuidPageDto } from '../http/paging.dto';
import { JodPrice } from '../properties/dto/public-property.dto';

export class RentLedgerQuery extends UuidPageDto {
  @ApiProperty({ format: 'uuid' })
  @IsUUID()
  contractId!: string;
}

export class CreateRentCharge {
  @ApiProperty({ format: 'uuid' })
  @IsUUID()
  contractId!: string;

  @ApiProperty({ format: 'date' })
  @Matches(/^(?!0000)\d{4}-\d{2}-\d{2}$/)
  @IsDateString({ strict: true })
  dueOn!: string;
}

export class RentChargeEvent {
  @ApiProperty({ format: 'uuid' }) id!: string;
  @ApiProperty({ format: 'uuid' }) actorId!: string;
  @ApiProperty({ enum: ['payment_simulated', 'reconciled'] }) action!:
    'payment_simulated' | 'reconciled';
  @ApiProperty({ enum: ['manual_demo', 'cliq_demo'], nullable: true })
  paymentMethod!: 'manual_demo' | 'cliq_demo' | null;
  @ApiProperty({ format: 'date-time' }) createdAt!: string;
}

export class RentCharge {
  @ApiProperty({ format: 'uuid' }) id!: string;
  @ApiProperty({ format: 'uuid' }) contractId!: string;
  @ApiProperty({ format: 'uuid' }) createdBy!: string;
  @ApiProperty({ format: 'date' }) dueOn!: string;
  @ApiProperty({ type: JodPrice }) amount!: JodPrice;
  @ApiProperty({ enum: ['simulated'] }) mode!: 'simulated';
  @ApiProperty({ enum: ['due', 'payment_simulated', 'reconciled'] }) status!:
    'due' | RentChargeEvent['action'];
  @ApiProperty({ format: 'date-time' }) createdAt!: string;
  @ApiProperty({ type: [RentChargeEvent] }) events!: RentChargeEvent[];
}

export class RentLedgerPage {
  @ApiProperty({ type: [RentCharge] }) items!: RentCharge[];
  @ApiProperty({ type: String, format: 'uuid', nullable: true }) nextCursor!:
    string | null;
}
