import { Module } from '@nestjs/common';
import { MaintenancePhotosController } from './maintenance-photos.controller';
import { MaintenancePhotosService } from './maintenance-photos.service';
import { MaintenanceController } from './maintenance.controller';
import { MaintenanceService } from './maintenance.service';

@Module({
  controllers: [MaintenanceController, MaintenancePhotosController],
  providers: [MaintenanceService, MaintenancePhotosService],
})
export class MaintenanceModule {}
