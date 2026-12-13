import { Module } from '@nestjs/common';
import { ProfilesService } from './profiles.service';
import { ProfilesController } from './profiles.controller';
import { DemoIdentityController } from './demo-identity.controller';
import { DemoIdentityService } from './demo-identity.service';

@Module({
  controllers: [ProfilesController, DemoIdentityController],
  providers: [ProfilesService, DemoIdentityService],
})
export class ProfilesModule {}
