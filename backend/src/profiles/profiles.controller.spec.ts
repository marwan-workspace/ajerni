import {
  InternalServerErrorException,
  NotFoundException,
} from '@nestjs/common';
import { SupabaseService } from '../supabase/supabase.service';
import { ProfilesController } from './profiles.controller';

describe('ProfilesController', () => {
  const maybeSingle = jest.fn();
  const eq = jest.fn().mockReturnValue({
    maybeSingle: () => ({ returns: maybeSingle }),
  });
  const select = jest.fn().mockReturnValue({ eq });
  const from = jest.fn().mockReturnValue({ select });
  const getUserClient = jest.fn().mockReturnValue({ from });
  const controller = new ProfilesController({
    getUserClient,
  } as unknown as SupabaseService);
  const request = { user: { id: 'user-id', accessToken: 'user-token' } };

  beforeEach(() => jest.clearAllMocks());

  it('returns the profile for the authenticated user', async () => {
    const profile = { id: 'user-id', full_name: 'Test User' };
    maybeSingle.mockResolvedValueOnce({ data: profile, error: null });

    await expect(controller.getMe(request)).resolves.toEqual(profile);
    expect(getUserClient).toHaveBeenCalledWith('user-token');
    expect(from).toHaveBeenCalledWith('profiles');
    expect(eq).toHaveBeenCalledWith('id', 'user-id');
  });

  it('returns not found when the profile is missing', async () => {
    maybeSingle.mockResolvedValueOnce({ data: null, error: null });

    await expect(controller.getMe(request)).rejects.toBeInstanceOf(
      NotFoundException,
    );
  });

  it('reports database errors', async () => {
    maybeSingle.mockResolvedValueOnce({
      data: null,
      error: { message: 'Database unavailable' },
    });

    await expect(controller.getMe(request)).rejects.toBeInstanceOf(
      InternalServerErrorException,
    );
  });
});
