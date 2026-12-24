import {
  Body,
  Controller,
  Delete,
  Get,
  Header,
  Param,
  ParseUUIDPipe,
  Patch,
  Put,
  Req,
  StreamableFile,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBadRequestResponse,
  ApiBearerAuth,
  ApiConflictResponse,
  ApiForbiddenResponse,
  ApiNotFoundResponse,
  ApiOkResponse,
  ApiProduces,
  ApiTags,
  ApiUnauthorizedResponse,
} from '@nestjs/swagger';
import { SupabaseAuthGuard } from '../auth/supabase-auth.guard';
import type { AuthenticatedRequest } from '../auth/supabase-auth.guard';
import { ApiErrorResponse } from '../http/api-error.filter';
import { AddMaintenancePhotoDto } from '../maintenance/maintenance-photos.dto';
import {
  ProfileDetailsDto,
  ProfileMeResponse,
  ProvisionProfileDto,
  RenameProfileDto,
} from './dto/profile-me.dto';
import { ProfilePicturesService } from './profile-pictures.service';
import { ProfilesService } from './profiles.service';

@ApiTags('Profiles')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ type: ApiErrorResponse })
@UseGuards(SupabaseAuthGuard)
@Controller('profiles')
export class ProfilesController {
  constructor(
    private readonly profiles: ProfilesService,
    private readonly pictures: ProfilePicturesService,
  ) {}

  @Put('me/picture')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: ProfileMeResponse })
  @ApiBadRequestResponse({ type: ApiErrorResponse })
  async savePicture(
    @Req() { user }: AuthenticatedRequest,
    @Body() input: AddMaintenancePhotoDto,
  ) {
    await this.pictures.save(user, input);
    return this.profiles.getMe(user);
  }

  @Delete('me/picture')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: ProfileMeResponse })
  async removePicture(@Req() { user }: AuthenticatedRequest) {
    await this.pictures.remove(user);
    return this.profiles.getMe(user);
  }

  @Get(':id/picture')
  @Header('Cache-Control', 'no-store')
  @Header('X-Content-Type-Options', 'nosniff')
  @ApiProduces('image/webp')
  @ApiOkResponse({ schema: { type: 'string', format: 'binary' } })
  @ApiNotFoundResponse({ type: ApiErrorResponse })
  async picture(
    @Req() { user }: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return new StreamableFile(await this.pictures.read(user, id), {
      type: 'image/webp',
    });
  }

  @Get('me/details')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: ProfileDetailsDto })
  @ApiNotFoundResponse({ type: ApiErrorResponse })
  details(@Req() { user }: AuthenticatedRequest) {
    return this.profiles.details(user);
  }

  @Put('me/details')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: ProfileDetailsDto })
  @ApiBadRequestResponse({ type: ApiErrorResponse })
  @ApiNotFoundResponse({ type: ApiErrorResponse })
  @ApiConflictResponse({ type: ApiErrorResponse })
  saveDetails(@Req() { user }: AuthenticatedRequest, @Body() input: ProfileDetailsDto) {
    return this.profiles.details(user, input);
  }

  @Get('me')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: ProfileMeResponse })
  getMe(@Req() { user }: Pick<AuthenticatedRequest, 'user'>) {
    return this.profiles.getMe(user);
  }

  @Put('me')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: ProfileMeResponse })
  @ApiForbiddenResponse({ type: ApiErrorResponse })
  @ApiConflictResponse({ type: ApiErrorResponse })
  provision(
    @Req() { user }: AuthenticatedRequest,
    @Body() input: ProvisionProfileDto,
  ) {
    return this.profiles.provision(user, input.fullName);
  }

  @Patch('me')
  @Header('Cache-Control', 'no-store')
  @ApiOkResponse({ type: ProfileMeResponse })
  @ApiBadRequestResponse({ type: ApiErrorResponse })
  @ApiNotFoundResponse({ type: ApiErrorResponse })
  rename(
    @Req() { user }: AuthenticatedRequest,
    @Body() input: RenameProfileDto,
  ) {
    return this.profiles.rename(user, input.fullName);
  }
}
