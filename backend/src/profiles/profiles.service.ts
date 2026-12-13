import {
  Injectable,
  InternalServerErrorException,
  NotFoundException,
} from '@nestjs/common';
import type { AuthenticatedUser } from '../auth/supabase-auth.guard';
import { throwDataApiError } from '../supabase/data-api-error';
import { SupabaseService } from '../supabase/supabase.service';
import type { ProfileMeResponse } from './dto/profile-me.dto';

@Injectable()
export class ProfilesService {
  constructor(private readonly supabase: SupabaseService) {}

  async getMe(user: AuthenticatedUser): Promise<ProfileMeResponse> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .from('profiles')
      .select('id, full_name, role, avatar_url, is_verified, created_at')
      .eq('id', user.id)
      .maybeSingle()
      .returns<ProfileMeResponse | null>();

    if (error) throw new InternalServerErrorException('Unable to load profile');
    if (!data)
      throw new NotFoundException('Profile not initialized for this user');
    return data;
  }

  async rename(
    user: AuthenticatedUser,
    fullName: string,
  ): Promise<ProfileMeResponse> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('rename_my_profile', { p_full_name: fullName })
      .overrideTypes<unknown, { merge: false }>();
    if (error || !data) throwDataApiError(error);
    return data as ProfileMeResponse;
  }

  async provision(
    user: AuthenticatedUser,
    fullName: string,
  ): Promise<ProfileMeResponse> {
    const { error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('provision_my_profile', { p_full_name: fullName });
    if (error) throwDataApiError(error);
    return this.getMe(user);
  }
}
