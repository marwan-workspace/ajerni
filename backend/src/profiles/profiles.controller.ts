import {
  Controller,
  Get,
  InternalServerErrorException,
  NotFoundException,
  Req,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { SupabaseAuthGuard } from '../auth/supabase-auth.guard';
import { SupabaseService } from '../supabase/supabase.service';

type AuthenticatedUser = {
  id: string;
  email?: string;
  accessToken: string;
};

@ApiTags('Profiles')
@Controller('profiles')
export class ProfilesController {
  constructor(private readonly supabaseService: SupabaseService) {}

  @ApiBearerAuth()
  @UseGuards(SupabaseAuthGuard)
  @Get('me')
  async getMe(@Req() req: unknown) {
    const user = (req as { user: AuthenticatedUser }).user;
    const client = this.supabaseService.getUserClient(user.accessToken);
    const { data, error } = await client
      .from('profiles')
      .select('id, full_name, role, avatar_url, is_verified, created_at')
      .eq('id', user.id)
      .maybeSingle();

    if (error) {
      throw new InternalServerErrorException(error.message);
    }
    if (!data) {
      throw new NotFoundException('Profile not initialized for this user');
    }
    return data;
  }
}