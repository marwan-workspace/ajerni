import { BadRequestException, NotFoundException } from '@nestjs/common';
import sharp from 'sharp';
import type { SupabaseService } from '../supabase/supabase.service';
import { ProfilePicturesService } from './profile-pictures.service';

describe('ProfilePicturesService', () => {
  const user = { id: 'person', accessToken: 'token' };
  const userRpc = jest.fn();
  const abortSignal = jest.fn();
  const adminRpc = jest.fn().mockReturnValue({ abortSignal });
  const service = new ProfilePicturesService({
    getUserClient: () => ({ rpc: userRpc }),
    getAdminClient: () => ({ rpc: adminRpc }),
  } as unknown as SupabaseService);

  beforeEach(() => jest.clearAllMocks());

  it('stores a square picture without metadata, only for the caller', async () => {
    abortSignal.mockResolvedValue({ error: null });
    const source = await sharp({
      create: { width: 600, height: 300, channels: 3, background: 'green' },
    })
      .withExif({ IFD0: { Copyright: 'private' } })
      .jpeg()
      .toBuffer();
    await service.save(user, {
      contentType: 'image/jpeg',
      image: source.toString('base64'),
    });
    const [name, args] = adminRpc.mock.calls[0] as [
      string,
      { p_actor: string; p_webp: string },
    ];
    expect(name).toBe('store_profile_picture');
    expect(args.p_actor).toBe('person');
    const stored = await sharp(Buffer.from(args.p_webp, 'base64')).metadata();
    expect(stored).toMatchObject({ format: 'webp', width: 384, height: 384 });
    expect(stored.exif).toBeUndefined();
  });

  it('refuses a file that is not a picture', async () => {
    await expect(
      service.save(user, {
        contentType: 'image/png',
        image: Buffer.from('<svg></svg>').toString('base64'),
      }),
    ).rejects.toBeInstanceOf(BadRequestException);
    expect(adminRpc).not.toHaveBeenCalled();
  });

  it('answers not found when the caller may not see the picture', async () => {
    userRpc.mockResolvedValue({ data: null, error: null });
    await expect(service.read(user, 'stranger')).rejects.toBeInstanceOf(
      NotFoundException,
    );
  });
});
