import { Module } from '@nestjs/common';
import { ProfilePicturesService } from './profile-pictures.service';
import { ProfilesService } from './profiles.service';
import { ProfilesController } from './profiles.controller';
import { SimulatedIdentityController } from './simulated-identity.controller';
import { SimulatedIdentityService } from './simulated-identity.service';

@Module({
  controllers: [ProfilesController, SimulatedIdentityController],
  providers: [ProfilesService, ProfilePicturesService, SimulatedIdentityService],
})
export class ProfilesModule {}
