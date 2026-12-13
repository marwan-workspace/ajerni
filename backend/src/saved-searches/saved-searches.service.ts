import { Injectable } from '@nestjs/common';
import type { AuthenticatedUser } from '../auth/supabase-auth.guard';
import type { UuidPageDto } from '../http/paging.dto';
import { validatePropertySearchBounds } from '../properties/dto/public-property.dto';
import { throwDataApiError } from '../supabase/data-api-error';
import { SupabaseService } from '../supabase/supabase.service';
import type {
  SavedSearchDto,
  SavedSearchPageDto,
  SaveSearchDto,
} from './saved-searches.dto';

type SavedSearchRow = {
  id: string;
  name: string;
  city: string | null;
  purpose: SavedSearchDto['purpose'];
  min_price_jod: string | null;
  max_price_jod: string | null;
  alerts_enabled: boolean;
};

@Injectable()
export class SavedSearchesService {
  constructor(private readonly supabase: SupabaseService) {}

  async list(
    user: AuthenticatedUser,
    query: UuidPageDto,
  ): Promise<SavedSearchPageDto> {
    const limit = query.limit ?? 20;
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('read_saved_searches', {
        p_cursor: query.cursor ?? null,
        p_limit: limit + 1,
      })
      .returns<SavedSearchRow[]>();
    if (error || !Array.isArray(data)) throwDataApiError(error);
    return {
      items: data.slice(0, limit).map((row) => ({
        id: row.id,
        name: row.name,
        city: row.city,
        purpose: row.purpose,
        minPriceJod: row.min_price_jod,
        maxPriceJod: row.max_price_jod,
        alertsEnabled: row.alerts_enabled,
      })),
      nextCursor: data.length > limit ? data[limit - 1].id : null,
    };
  }

  async save(
    user: AuthenticatedUser,
    id: string,
    input: SaveSearchDto,
  ): Promise<void> {
    validatePropertySearchBounds(input);
    const { error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('put_saved_search', {
        p_id: id,
        p_name: input.name.trim(),
        p_city: input.city?.trim() ?? null,
        p_purpose: input.purpose ?? null,
        p_min_price_jod: input.minPriceJod ?? null,
        p_max_price_jod: input.maxPriceJod ?? null,
      });
    if (error) throwDataApiError(error);
  }

  async remove(user: AuthenticatedUser, id: string): Promise<void> {
    const { error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('remove_saved_search', { p_id: id });
    if (error) throwDataApiError(error);
  }

  async setAlerts(
    user: AuthenticatedUser,
    id: string,
    enabled: boolean,
  ): Promise<void> {
    const { error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('set_saved_search_alerts', { p_id: id, p_enabled: enabled });
    if (error) throwDataApiError(error);
  }
}
