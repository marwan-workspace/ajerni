import {
  Body,
  Controller,
  Get,
  Header,
  Put,
  Req,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiConflictResponse,
  ApiForbiddenResponse,
  ApiOkResponse,
  ApiTags,
  ApiUnauthorizedResponse,
} from '@nestjs/swagger';
import { SupabaseAuthGuard } from '../auth/supabase-auth.guard';
import type { AuthenticatedRequest } from '../auth/supabase-auth.guard';
import { ApiErrorResponse } from '../http/api-error.filter';
import { ProfileMeResponse, ProvisionProfileDto } from './dto/profile-me.dto';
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
}
