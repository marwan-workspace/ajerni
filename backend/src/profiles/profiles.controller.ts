import {
  Body,
  Controller,
  Get,
  Header,
  Patch,
  Put,
  Req,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBadRequestResponse,
  ApiBearerAuth,
  ApiConflictResponse,
  ApiForbiddenResponse,
  ApiNotFoundResponse,
  ApiOkResponse,
  ApiTags,
  ApiUnauthorizedResponse,
} from '@nestjs/swagger';
import { SupabaseAuthGuard } from '../auth/supabase-auth.guard';
import type { AuthenticatedRequest } from '../auth/supabase-auth.guard';
import { ApiErrorResponse } from '../http/api-error.filter';
import {
  ProfileMeResponse,
  ProvisionProfileDto,
  RenameProfileDto,
} from './dto/profile-me.dto';
import { ProfilesService } from './profiles.service';

@ApiTags('Profiles')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ type: ApiErrorResponse })
@UseGuards(SupabaseAuthGuard)
@Controller('profiles')
export class ProfilesController {
  constructor(private readonly profiles: ProfilesService) {}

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
