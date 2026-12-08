import {
  Body,
  Controller,
  Delete,
  Get,
  Header,
  HttpCode,
  Param,
  ParseUUIDPipe,
  Put,
  Query,
  Req,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiNoContentResponse,
  ApiOkResponse,
  ApiTags,
  ApiUnauthorizedResponse,
} from '@nestjs/swagger';
import { SupabaseAuthGuard } from '../auth/supabase-auth.guard';
import type { AuthenticatedRequest } from '../auth/supabase-auth.guard';
import { ApiErrorResponse } from '../http/api-error.filter';
import { UuidPageDto } from '../http/paging.dto';
import {
  FavoriteCollectionName,
  FavoriteCollectionQuery,
  FavoriteCollections,
} from './dto/favorite-collection.dto';
import { PropertyPage } from './dto/public-property.dto';
import { PropertiesService } from './properties.service';

@ApiTags('Favorites')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ type: ApiErrorResponse })
@UseGuards(SupabaseAuthGuard)
@Controller('favorites')
export class PropertyFavoritesController {
  constructor(private readonly properties: PropertiesService) {}

  @Get()
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: PropertyPage })
  list(@Req() req: AuthenticatedRequest, @Query() query: UuidPageDto) {
    return this.properties.listFavorites(req.user, query);
  }

  @Get('collections')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: FavoriteCollections })
  collections(
    @Req() req: AuthenticatedRequest,
    @Query() query: FavoriteCollectionQuery,
  ) {
    return this.properties.listCollections(req.user, query.propertyId);
  }

  @Put('collections/:id')
  @HttpCode(204)
  @ApiNoContentResponse()
  saveCollection(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: FavoriteCollectionName,
  ) {
    return this.properties.saveCollection(req.user, id, body.name);
  }

  @Delete('collections/:id')
  @HttpCode(204)
  @ApiNoContentResponse()
  deleteCollection(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.properties.deleteCollection(req.user, id);
  }

  @Get('collections/:id/listings')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: PropertyPage })
  collectionListings(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Query() query: UuidPageDto,
  ) {
    return this.properties.listFavorites(req.user, query, id);
  }

  @Put('collections/:id/listings/:propertyId')
  @HttpCode(204)
  @ApiNoContentResponse()
  addToCollection(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('propertyId', ParseUUIDPipe) propertyId: string,
  ) {
    return this.properties.setCollectionItem(req.user, id, propertyId, true);
  }

  @Delete('collections/:id/listings/:propertyId')
  @HttpCode(204)
  @ApiNoContentResponse()
  removeFromCollection(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('propertyId', ParseUUIDPipe) propertyId: string,
  ) {
    return this.properties.setCollectionItem(req.user, id, propertyId, false);
  }

  @Put(':id')
  @HttpCode(204)
  @ApiNoContentResponse()
  save(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.properties.setFavorite(req.user, id, true);
  }

  @Delete(':id')
  @HttpCode(204)
  @ApiNoContentResponse()
  remove(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.properties.setFavorite(req.user, id, false);
  }
}
