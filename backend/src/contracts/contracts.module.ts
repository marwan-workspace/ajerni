import { Module } from '@nestjs/common';
import { ContractsService } from './contracts.service';
import { ContractsController } from './contracts.controller';
import { ContractReviewsController } from './contract-reviews.controller';
import { ContractReviewsService } from './contract-reviews.service';
import { DemoSigningController } from './demo-signing.controller';
import { DemoSigningService } from './demo-signing.service';

@Module({
  controllers: [
    ContractsController,
    ContractReviewsController,
    DemoSigningController,
  ],
  providers: [ContractsService, ContractReviewsService, DemoSigningService],
})
export class ContractsModule {}
