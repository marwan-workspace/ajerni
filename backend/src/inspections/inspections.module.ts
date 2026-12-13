import { Module } from '@nestjs/common';
import { InspectionsService } from './inspections.service';
import { InspectionsController } from './inspections.controller';
import { InspectionEvidenceController } from './inspection-evidence.controller';
import { InspectionEvidenceService } from './inspection-evidence.service';

import { InspectionPhotosController } from './inspection-photos.controller';
import { InspectionPhotosService } from './inspection-photos.service';

@Module({
  controllers: [
    InspectionsController,
    InspectionEvidenceController,
    InspectionPhotosController,
  ],
  providers: [
    InspectionsService,
    InspectionEvidenceService,
    InspectionPhotosService,
  ],
})
export class InspectionsModule {}
