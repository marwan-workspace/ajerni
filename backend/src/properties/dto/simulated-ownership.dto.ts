import { ApiProperty } from '@nestjs/swagger';
import { IsIn } from 'class-validator';

const scenarios = ['sample_match', 'sample_incomplete'] as const;
const decisions = ['demo_approved', 'demo_declined'] as const;

export class SubmitSimulatedOwnershipDto {
  @ApiProperty({ enum: scenarios })
  @IsIn(scenarios)
  scenario!: (typeof scenarios)[number];
}

export class DecideSimulatedOwnershipDto {
  @ApiProperty({ enum: decisions })
  @IsIn(decisions)
  decision!: (typeof decisions)[number];
}

export class SimulatedOwnershipCaseDto extends SubmitSimulatedOwnershipDto {
  @ApiProperty({ format: 'uuid' })
  id!: string;

  @ApiProperty({ format: 'uuid' })
  listingId!: string;

  @ApiProperty({ enum: ['pending', ...decisions] })
  status!: 'pending' | (typeof decisions)[number];
}

export class SimulatedOwnershipStateDto {
  @ApiProperty({ type: SimulatedOwnershipCaseDto, nullable: true })
  request!: SimulatedOwnershipCaseDto | null;
}

export class SimulatedOwnershipQueueDto {
  @ApiProperty({ type: [SimulatedOwnershipCaseDto] })
  items!: SimulatedOwnershipCaseDto[];
}
