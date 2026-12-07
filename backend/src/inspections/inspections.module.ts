import { Module } from '@nestjs/common';
import { InspectionsService } from './inspections.service';
import { InspectionsController } from './inspections.controller';
import { InspectionEvidenceController } from './inspection-evidence.controller';
import { InspectionEvidenceService } from './inspection-evidence.service';

@Module({
  controllers: [InspectionsController, InspectionEvidenceController],
  providers: [InspectionsService, InspectionEvidenceService],
})
export class InspectionsModule {}
