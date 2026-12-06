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
  ApiBearerAuth,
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
import { PropertyDraft, SavePropertyDraft } from './dto/property-draft.dto';
import {
  ListPropertiesQuery,
  PropertyPage,
  PublicProperty,
} from './dto/public-property.dto';
import { PropertiesService } from './properties.service';

@ApiTags('Properties')
@Controller('properties')
export class PropertiesController {
  constructor(private readonly properties: PropertiesService) {}

  @Get()
  @ApiOkResponse({ type: PropertyPage })
  list(@Query() query: ListPropertiesQuery): Promise<PropertyPage> {
    return this.properties.list(query);
  }

  @Get(':id')
  @ApiOkResponse({ type: PublicProperty })
  find(@Param('id', new ParseUUIDPipe()) id: string): Promise<PublicProperty> {
    return this.properties.find(id);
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
