import { Module } from '@nestjs/common';
import { ContractsService } from './contracts.service';
import { ContractsController } from './contracts.controller';
import { ContractReviewsController } from './contract-reviews.controller';
import { ContractReviewsService } from './contract-reviews.service';
import { DemoSigningController } from './demo-signing.controller';
import { DemoSigningService } from './demo-signing.service';
import {
  DemoDocumentController,
  DemoDocumentVerificationController,
} from './demo-document.controller';
import { DemoDocumentService } from './demo-document.service';

@Module({
  controllers: [
    ContractsController,
    ContractReviewsController,
    DemoSigningController,
    DemoDocumentController,
    DemoDocumentVerificationController,
  ],
  providers: [
    ContractsService,
    ContractReviewsService,
    DemoSigningService,
    DemoDocumentService,
  ],
})
export class ContractsModule {}
