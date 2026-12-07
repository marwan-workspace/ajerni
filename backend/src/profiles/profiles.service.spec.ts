import {
  ConflictException,
  ForbiddenException,
  InternalServerErrorException,
  NotFoundException,
} from '@nestjs/common';
import { SupabaseService } from '../supabase/supabase.service';
import { ProfilesService } from './profiles.service';

describe('ProfilesService', () => {
  const maybeSingle = jest.fn();
  const eq = jest.fn().mockReturnValue({
    maybeSingle: () => ({ returns: maybeSingle }),
  });
  const select = jest.fn().mockReturnValue({ eq });
  const from = jest.fn().mockReturnValue({ select });
  const rpc = jest.fn();
  const getUserClient = jest.fn().mockReturnValue({ from, rpc });
  const service = new ProfilesService({
    getUserClient,
  } as unknown as SupabaseService);
  const user = { id: 'user-id', accessToken: 'user-token' };

  beforeEach(() => jest.clearAllMocks());

  it('returns the profile for the authenticated user', async () => {
    const profile = { id: 'user-id', full_name: 'Test User' };
    maybeSingle.mockResolvedValueOnce({ data: profile, error: null });

    await expect(service.getMe(user)).resolves.toEqual(profile);
    expect(getUserClient).toHaveBeenCalledWith('user-token');
    expect(from).toHaveBeenCalledWith('profiles');
    expect(eq).toHaveBeenCalledWith('id', 'user-id');
  });

  it('returns not found when the profile is missing', async () => {
    maybeSingle.mockResolvedValueOnce({ data: null, error: null });

    await expect(service.getMe(user)).rejects.toBeInstanceOf(NotFoundException);
  });

  it('reports database errors', async () => {
    maybeSingle.mockResolvedValueOnce({
      data: null,
      error: { message: 'Database unavailable' },
    });

    await expect(service.getMe(user)).rejects.toBeInstanceOf(
      InternalServerErrorException,
    );
  });

  it('provisions using the verified user session and returns the public fields', async () => {
    const profile = { id: user.id, full_name: 'Test User', role: 'tenant' };
    rpc.mockResolvedValueOnce({ error: null });
    maybeSingle.mockResolvedValueOnce({ data: profile, error: null });

    await expect(service.provision(user, 'Test User')).resolves.toEqual(
      profile,
    );
    expect(rpc).toHaveBeenCalledWith('provision_my_profile', {
      p_full_name: 'Test User',
    });
    expect(getUserClient).toHaveBeenCalledWith(user.accessToken);
  });

  it.each([
    ['42501', ForbiddenException],
    ['P0001', ConflictException],
  ])('maps a failed provisioning RPC with code %s', async (code, exception) => {
    rpc.mockResolvedValueOnce({ error: { code } });
    await expect(service.provision(user, 'Test User')).rejects.toBeInstanceOf(
      exception,
    );
    expect(from).not.toHaveBeenCalled();
  });
});
