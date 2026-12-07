import { Module } from '@nestjs/common';
import { PropertiesService } from './properties.service';
import { PropertiesController } from './properties.controller';
import { PropertyFavoritesController } from './property-favorites.controller';

@Module({
  controllers: [PropertiesController, PropertyFavoritesController],
  providers: [PropertiesService],
})
export class PropertiesModule {}
