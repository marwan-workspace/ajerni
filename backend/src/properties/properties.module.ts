import { Module } from '@nestjs/common';
import { PropertiesService } from './properties.service';
import { PropertiesController } from './properties.controller';
import { PropertyFavoritesController } from './property-favorites.controller';
import { ListingPhotosController } from './listing-photos.controller';
import { ListingPhotosService } from './listing-photos.service';
import {
  OwnerListingGalleryController,
  PublicListingGalleryController,
} from './listing-gallery.controller';
import { ListingGalleryService } from './listing-gallery.service';
import { SimulatedOwnershipController } from './simulated-ownership.controller';
import { SimulatedOwnershipService } from './simulated-ownership.service';

@Module({
  controllers: [
    PropertiesController,
    PropertyFavoritesController,
    ListingPhotosController,
    OwnerListingGalleryController,
    PublicListingGalleryController,
    SimulatedOwnershipController,
  ],
  providers: [
    PropertiesService,
    ListingPhotosService,
    ListingGalleryService,
    SimulatedOwnershipService,
  ],
})
export class PropertiesModule {}
