import { Module } from '@nestjs/common';
import { ContractsService } from './contracts.service';
import { ContractsController } from './contracts.controller';
import { ContractReviewsController } from './contract-reviews.controller';
import { ContractReviewsService } from './contract-reviews.service';

@Module({
  controllers: [ContractsController, ContractReviewsController],
  providers: [ContractsService, ContractReviewsService],
})
export class ContractsModule {}
