import { ApiProperty } from '@nestjs/swagger';
import { IsIn } from 'class-validator';

const scenarios = ['sample_match', 'sample_incomplete'] as const;
const decisions = ['demo_approved', 'demo_declined'] as const;

export class SubmitSimulatedIdentityDto {
  @ApiProperty({ enum: scenarios })
  @IsIn(scenarios)
  scenario!: (typeof scenarios)[number];
}

export class DecideSimulatedIdentityDto {
  @ApiProperty({ enum: decisions })
  @IsIn(decisions)
  decision!: (typeof decisions)[number];
}

export class SimulatedIdentityCaseDto extends SubmitSimulatedIdentityDto {
  @ApiProperty({ format: 'uuid' })
  id!: string;
  @ApiProperty({ enum: ['pending', ...decisions] })
  status!: 'pending' | (typeof decisions)[number];
}

export class SimulatedIdentityStateDto {
  @ApiProperty()
  canReview!: boolean;
  @ApiProperty({ type: SimulatedIdentityCaseDto, nullable: true })
  request!: SimulatedIdentityCaseDto | null;
}

export class SimulatedIdentityQueueDto {
  @ApiProperty({ type: [SimulatedIdentityCaseDto] })
  items!: SimulatedIdentityCaseDto[];
}
