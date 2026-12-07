import { Module } from '@nestjs/common';
import { PropertiesService } from './properties.service';
import { PropertiesController } from './properties.controller';
import { PropertyFavoritesController } from './property-favorites.controller';
import { ListingPhotosController } from './listing-photos.controller';
import { ListingPhotosService } from './listing-photos.service';

@Module({
  controllers: [
    PropertiesController,
    PropertyFavoritesController,
    ListingPhotosController,
  ],
  providers: [PropertiesService, ListingPhotosService],
})
export class PropertiesModule {}
