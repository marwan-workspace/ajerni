import { Module } from '@nestjs/common';
import { MaintenanceAssignmentController } from './maintenance-assignment.controller';
import { MaintenanceAssignmentService } from './maintenance-assignment.service';
import { MaintenancePhotosController } from './maintenance-photos.controller';
import { MaintenancePhotosService } from './maintenance-photos.service';
import { MaintenanceController } from './maintenance.controller';
import { MaintenanceService } from './maintenance.service';

@Module({
  controllers: [
    MaintenanceController,
    MaintenancePhotosController,
    MaintenanceAssignmentController,
  ],
  providers: [
    MaintenanceService,
    MaintenancePhotosService,
    MaintenanceAssignmentService,
  ],
})
export class MaintenanceModule {}
