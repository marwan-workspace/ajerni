import { Module } from '@nestjs/common';
import { ContractsService } from './contracts.service';
import { ContractsController } from './contracts.controller';
import { ContractReviewsController } from './contract-reviews.controller';
import { ContractReviewsService } from './contract-reviews.service';
import { SimulatedSigningController } from './simulated-signing.controller';
import { SimulatedSigningService } from './simulated-signing.service';
import {
  SimulatedDocumentController,
  SimulatedDocumentVerificationController,
} from './simulated-document.controller';
import { SimulatedDocumentService } from './simulated-document.service';

@Module({
  controllers: [
    ContractsController,
    ContractReviewsController,
    SimulatedSigningController,
    SimulatedDocumentController,
    SimulatedDocumentVerificationController,
  ],
  providers: [
    ContractsService,
    ContractReviewsService,
    SimulatedSigningService,
    SimulatedDocumentService,
  ],
})
export class ContractsModule {}
