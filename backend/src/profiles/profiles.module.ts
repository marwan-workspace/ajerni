import { Module } from '@nestjs/common';
import { ProfilesService } from './profiles.service';
import { ProfilesController } from './profiles.controller';
import { SimulatedIdentityController } from './simulated-identity.controller';
import { SimulatedIdentityService } from './simulated-identity.service';

@Module({
  controllers: [ProfilesController, SimulatedIdentityController],
  providers: [ProfilesService, SimulatedIdentityService],
})
export class ProfilesModule {}
