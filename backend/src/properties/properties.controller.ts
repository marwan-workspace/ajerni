import {
  Body,
  Controller,
  Get,
  Header,
  HttpCode,
  Param,
  ParseUUIDPipe,
  Post,
  Put,
  Query,
  Req,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBadRequestResponse,
  ApiNotFoundResponse,
  ApiBearerAuth,
  ApiConflictResponse,
  ApiCreatedResponse,
  ApiForbiddenResponse,
  ApiNoContentResponse,
  ApiOkResponse,
  ApiTags,
  ApiUnauthorizedResponse,
} from '@nestjs/swagger';
import { SupabaseAuthGuard } from '../auth/supabase-auth.guard';
import type { AuthenticatedRequest } from '../auth/supabase-auth.guard';
import { ApiErrorResponse } from '../http/api-error.filter';
import {
  OwnedPropertiesQuery,
  OwnedProperty,
  OwnedPropertyPage,
} from './dto/owned-property.dto';
import { PropertyDraft, SavePropertyDraft } from './dto/property-draft.dto';
import {
  OwnedListingDiscovery,
  OwnedListingSpecs,
} from './dto/listing-discovery.dto';
import {
  ListPropertiesQuery,
  PropertyPage,
  PublicProperty,
} from './dto/public-property.dto';
import { DealHome } from './dto/deal-home.dto';
import { PropertiesService } from './properties.service';

@ApiTags('Properties')
@Controller('properties')
export class PropertiesController {
  constructor(private readonly properties: PropertiesService) {}

  @Get()
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: PropertyPage })
  list(@Query() query: ListPropertiesQuery): Promise<PropertyPage> {
    return this.properties.list(query);
  }

  @Get(':id')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: PublicProperty })
  find(@Param('id', new ParseUUIDPipe()) id: string): Promise<PublicProperty> {
    return this.properties.find(id);
  }

  @Get('deals/:id')
  @Header('Cache-Control', 'no-store')
  @UseGuards(SupabaseAuthGuard)
  @ApiBearerAuth()
  @ApiOkResponse({ type: DealHome })
  @ApiUnauthorizedResponse({ type: ApiErrorResponse })
  dealHome(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ): Promise<DealHome> {
    return this.properties.dealHome(req.user, id);
  }

  @Get('mine')
  @Header('Cache-Control', 'no-store')
  @UseGuards(SupabaseAuthGuard)
  @ApiBearerAuth()
  @ApiOkResponse({ type: OwnedPropertyPage })
  @ApiUnauthorizedResponse({ type: ApiErrorResponse })
  ownedList(
    @Req() req: AuthenticatedRequest,
    @Query() query: OwnedPropertiesQuery,
  ) {
    return this.properties.ownedList(req.user, query);
  }

  @Get('mine/:id')
  @Header('Cache-Control', 'no-store')
  @UseGuards(SupabaseAuthGuard)
  @ApiBearerAuth()
  @ApiOkResponse({ type: OwnedProperty })
  @ApiUnauthorizedResponse({ type: ApiErrorResponse })
  ownedDetail(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.properties.ownedDetail(req.user, id);
  }

  @Get('mine/:id/discovery')
  @Header('Cache-Control', 'no-store')
  @UseGuards(SupabaseAuthGuard)
  @ApiBearerAuth()
  @ApiUnauthorizedResponse({ type: ApiErrorResponse })
  @ApiOkResponse({ type: OwnedListingDiscovery })
  ownedDiscovery(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.properties.ownedDiscovery(req.user, id);
  }

  @Put('mine/:id/discovery')
  @HttpCode(204)
  @UseGuards(SupabaseAuthGuard)
  @ApiBearerAuth()
  @ApiUnauthorizedResponse({ type: ApiErrorResponse })
  @ApiNoContentResponse()
  updateDiscovery(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() input: OwnedListingDiscovery,
  ) {
    return this.properties.saveOwnedDiscovery(req.user, id, input);
  }

  @Get('mine/:id/specs')
  @Header('Cache-Control', 'no-store')
  @UseGuards(SupabaseAuthGuard)
  @ApiBearerAuth()
  @ApiUnauthorizedResponse({ type: ApiErrorResponse })
  @ApiOkResponse({ type: OwnedListingSpecs })
  ownedSpecs(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.properties.ownedSpecs(req.user, id);
  }

  @Put('mine/:id/specs')
  @HttpCode(204)
  @UseGuards(SupabaseAuthGuard)
  @ApiBearerAuth()
  @ApiUnauthorizedResponse({ type: ApiErrorResponse })
  @ApiNoContentResponse()
  updateSpecs(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() input: OwnedListingSpecs,
  ) {
    return this.properties.saveOwnedSpecs(req.user, id, input);
  }

  @Post('mine/:id/mark-rented')
  @HttpCode(204)
  @UseGuards(SupabaseAuthGuard)
  @ApiBearerAuth()
  @ApiNoContentResponse({
    description: 'Marked as rented by the verified owner',
  })
  @ApiUnauthorizedResponse({ type: ApiErrorResponse })
  @ApiForbiddenResponse({ type: ApiErrorResponse })
  @ApiConflictResponse({ type: ApiErrorResponse })
  markRented(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.properties.markRented(req.user, id);
  }

  @Post('mine/:id/archive')
  @HttpCode(204)
  @UseGuards(SupabaseAuthGuard)
  @ApiBearerAuth()
  @ApiNoContentResponse({
    description: 'Archived an eligible listing or acknowledged an exact retry',
  })
  @ApiUnauthorizedResponse({ type: ApiErrorResponse })
  @ApiConflictResponse({ type: ApiErrorResponse })
  archive(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.properties.archive(req.user, id);
  }

  @Post('mine/:id/unpublish')
  @HttpCode(204)
  @UseGuards(SupabaseAuthGuard)
  @ApiBearerAuth()
  @ApiNoContentResponse({
    description:
      'Moved an available listing back to draft or acknowledged an exact retry',
  })
  @ApiUnauthorizedResponse({ type: ApiErrorResponse })
  @ApiConflictResponse({ type: ApiErrorResponse })
  @ApiBadRequestResponse({ type: ApiErrorResponse })
  @ApiNotFoundResponse({ type: ApiErrorResponse })
  unpublish(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.properties.unpublish(req.user, id);
  }

  @Post('mine/:id/unarchive')
  @HttpCode(204)
  @UseGuards(SupabaseAuthGuard)
  @ApiBearerAuth()
  @ApiNoContentResponse({
    description:
      'Restored an archived listing to draft or acknowledged an exact retry',
  })
  @ApiUnauthorizedResponse({ type: ApiErrorResponse })
  @ApiConflictResponse({ type: ApiErrorResponse })
  @ApiBadRequestResponse({ type: ApiErrorResponse })
  @ApiNotFoundResponse({ type: ApiErrorResponse })
  unarchive(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.properties.unarchive(req.user, id);
  }

  @Post()
  @UseGuards(SupabaseAuthGuard)
  @ApiBearerAuth()
  @ApiCreatedResponse({ type: PropertyDraft })
  @ApiUnauthorizedResponse({ type: ApiErrorResponse })
  @ApiForbiddenResponse({ type: ApiErrorResponse })
  createDraft(
    @Req() req: AuthenticatedRequest,
    @Body() input: SavePropertyDraft,
  ) {
    return this.properties.createDraft(req.user, input);
  }

  @Get('drafts/:id')
  @Header('Cache-Control', 'no-store')
  @UseGuards(SupabaseAuthGuard)
  @ApiBearerAuth()
  @ApiOkResponse({ type: PropertyDraft })
  @ApiUnauthorizedResponse({ type: ApiErrorResponse })
  findDraft(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.properties.findDraft(req.user, id);
  }

  @Put('drafts/:id')
  @UseGuards(SupabaseAuthGuard)
  @ApiBearerAuth()
  @ApiOkResponse({ type: PropertyDraft })
  @ApiUnauthorizedResponse({ type: ApiErrorResponse })
  @ApiForbiddenResponse({ type: ApiErrorResponse })
  replaceDraft(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() input: SavePropertyDraft,
  ) {
    return this.properties.replaceDraft(req.user, id, input);
  }

  @Post('drafts/:id/publish')
  @HttpCode(204)
  @UseGuards(SupabaseAuthGuard)
  @ApiBearerAuth()
  @ApiNoContentResponse({ description: 'Published by the verified owner' })
  @ApiUnauthorizedResponse({ type: ApiErrorResponse })
  @ApiForbiddenResponse({ type: ApiErrorResponse })
  publish(
    @Req() req: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.properties.publish(req.user, id);
  }
}
