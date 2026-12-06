import {
  Controller,
  Get,
  Header,
  InternalServerErrorException,
  NotFoundException,
  Req,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiOkResponse,
  ApiProperty,
  ApiTags,
  ApiUnauthorizedResponse,
} from '@nestjs/swagger';
import { SupabaseAuthGuard } from '../auth/supabase-auth.guard';
import type { AuthenticatedRequest } from '../auth/supabase-auth.guard';
import { ApiErrorResponse } from '../http/api-error.filter';
import { SupabaseService } from '../supabase/supabase.service';

class ProfileMeResponse {
  @ApiProperty({ format: 'uuid' })
  id!: string;

  @ApiProperty()
  full_name!: string;

  @ApiProperty({ enum: ['tenant', 'lessor', 'admin'] })
  role!: 'tenant' | 'lessor' | 'admin';

  @ApiProperty({ type: String, nullable: true })
  avatar_url!: string | null;

  @ApiProperty()
  is_verified!: boolean;

  @ApiProperty({ format: 'date-time' })
  created_at!: string;
}

@ApiTags('Profiles')
@Controller('profiles')
export class ProfilesController {
  constructor(private readonly supabaseService: SupabaseService) {}

  @ApiBearerAuth()
  @ApiOkResponse({ type: ProfileMeResponse })
  @ApiUnauthorizedResponse({ type: ApiErrorResponse })
  @UseGuards(SupabaseAuthGuard)
  @Header('Cache-Control', 'no-store')
  @Get('me')
  async getMe(
    @Req() { user }: Pick<AuthenticatedRequest, 'user'>,
  ): Promise<ProfileMeResponse> {
    const client = this.supabaseService.getUserClient(user.accessToken);
    const { data, error } = await client
      .from('profiles')
      .select('id, full_name, role, avatar_url, is_verified, created_at')
      .eq('id', user.id)
      .maybeSingle()
      .returns<ProfileMeResponse | null>();

    if (error) {
      throw new InternalServerErrorException('Unable to load profile');
    }
    if (!data) {
      throw new NotFoundException('Profile not initialized for this user');
    }
    return data;
  }
}
