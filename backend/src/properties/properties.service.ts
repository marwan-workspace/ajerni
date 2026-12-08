import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
  ServiceUnavailableException,
} from '@nestjs/common';
import type { AuthenticatedUser } from '../auth/supabase-auth.guard';
import type { UuidPageDto } from '../http/paging.dto';
import { throwDataApiError } from '../supabase/data-api-error';
import { SupabaseService } from '../supabase/supabase.service';
import type {
  OwnedPropertiesQuery,
  OwnedProperty,
  OwnedPropertyPage,
} from './dto/owned-property.dto';
import { PropertyDraft, SavePropertyDraft } from './dto/property-draft.dto';
import type { FavoriteCollections } from './dto/favorite-collection.dto';
import {
  JodPrice,
  ListPropertiesQuery,
  PropertyPage,
  PublicProperty,
  validatePropertySearchBounds,
} from './dto/public-property.dto';

const publicColumns =
  'id,title,description,city,listing_purpose,rental_price_monthly,sale_price';

type PropertyRow = {
  id: string;
  title: string;
  description: string | null;
  city: string;
  listing_purpose: PublicProperty['listingPurpose'];
  rental_price_monthly: number | null;
  sale_price: number | null;
};

type OwnedPropertyRow = PropertyRow & {
  address_line: string;
  status: OwnedProperty['status'];
};

function jod(value: number | null): JodPrice | null {
  // The current bounded scale-2 NUMERIC columns round-trip at scale 2.
  return value === null
    ? null
    : { amount: value.toFixed(2) + '0', currency: 'JOD' };
}

function toPublicProperty(row: PropertyRow) {
  return {
    id: row.id,
    title: row.title,
    description: row.description,
    city: row.city,
    listingPurpose: row.listing_purpose,
    monthlyRent: jod(row.rental_price_monthly),
    salePrice: jod(row.sale_price),
  } satisfies PublicProperty;
}

function draftColumns(input: SavePropertyDraft) {
  const rent = input.monthlyRentJod ?? null;
  const sale = input.salePriceJod ?? null;
  const needsRent = input.listingPurpose !== 'sale';
  const needsSale = input.listingPurpose !== 'rent';
  if (needsRent !== (rent !== null) || needsSale !== (sale !== null)) {
    throw new BadRequestException(
      'Set price fields that match the listing purpose',
    );
  }
  return {
    title: input.title.trim(),
    description: input.description?.trim() || null,
    city: input.city.trim(),
    address_line: input.addressLine.trim(),
    listing_purpose: input.listingPurpose,
    rental_price_monthly: rent,
    sale_price: sale,
  };
}

function raiseWriteError(error: { code: string }): never {
  if (error.code === '42501') {
    throw new ForbiddenException('This property action is not permitted');
  }
  if (error.code === '23514' || error.code === '22003') {
    throw new BadRequestException('Invalid property details');
  }
  throw new ServiceUnavailableException('Properties unavailable');
}

@Injectable()
export class PropertiesService {
  constructor(private readonly supabase: SupabaseService) {}

  async listFavorites(
    user: AuthenticatedUser,
    query: UuidPageDto,
    collectionId?: string,
  ): Promise<PropertyPage> {
    const limit = query.limit ?? 20;
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc(
        collectionId ? 'read_favorite_collection' : 'read_property_favorites',
        {
          p_cursor: query.cursor ?? null,
          p_limit: limit + 1,
          ...(collectionId ? { p_collection_id: collectionId } : {}),
        },
      )
      .returns<PropertyRow[]>();
    if (error || !Array.isArray(data)) throwDataApiError(error);
    return {
      items: data.slice(0, limit).map(toPublicProperty),
      nextCursor: data.length > limit ? data[limit - 1].id : null,
    };
  }

  async listCollections(
    user: AuthenticatedUser,
    propertyId?: string,
  ): Promise<FavoriteCollections> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('list_favorite_collections', { p_property_id: propertyId ?? null })
      .returns<
        {
          id: string;
          name: string;
          listing_count: number;
          contains_listing: boolean;
        }[]
      >();
    if (error || !Array.isArray(data)) throwDataApiError(error);
    return {
      items: data.map((row) => ({
        id: row.id,
        name: row.name,
        listingCount: row.listing_count,
        containsListing: row.contains_listing,
      })),
    };
  }

  async saveCollection(
    user: AuthenticatedUser,
    id: string,
    name: string,
  ): Promise<void> {
    const { error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('save_favorite_collection', { p_id: id, p_name: name });
    if (error) throwDataApiError(error);
  }

  async deleteCollection(user: AuthenticatedUser, id: string): Promise<void> {
    const { error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('delete_favorite_collection', { p_id: id });
    if (error) throwDataApiError(error);
  }

  async setCollectionItem(
    user: AuthenticatedUser,
    id: string,
    propertyId: string,
    saved: boolean,
  ): Promise<void> {
    const { error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('set_favorite_collection_item', {
        p_collection_id: id,
        p_property_id: propertyId,
        p_saved: saved,
      });
    if (error) throwDataApiError(error);
  }

  async setFavorite(
    user: AuthenticatedUser,
    id: string,
    saved: boolean,
  ): Promise<void> {
    const { error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc(saved ? 'save_property_favorite' : 'remove_property_favorite', {
        p_id: id,
      });
    if (error) throwDataApiError(error);
  }

  private async ownedRows(
    user: AuthenticatedUser,
    id: string | null,
    query: OwnedPropertiesQuery,
    limit: number,
  ) {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('read_owned_properties', {
        p_cursor: query.cursor ?? null,
        p_id: id,
        p_status: query.status ?? null,
        p_limit: limit,
      })
      .returns<OwnedPropertyRow[]>();
    if (error || !Array.isArray(data)) throwDataApiError(error);
    return data.map((row) => ({
      ...toPublicProperty(row),
      addressLine: row.address_line,
      status: row.status,
    }));
  }

  async ownedList(
    user: AuthenticatedUser,
    query: OwnedPropertiesQuery,
  ): Promise<OwnedPropertyPage> {
    const limit = query.limit ?? 20;
    const rows = await this.ownedRows(user, null, query, limit + 1);
    return {
      items: rows.slice(0, limit),
      nextCursor: rows.length > limit ? rows[limit - 1].id : null,
    };
  }

  async ownedDetail(
    user: AuthenticatedUser,
    id: string,
  ): Promise<OwnedProperty> {
    const [row] = await this.ownedRows(user, id, {}, 1);
    if (!row) throw new NotFoundException('Property not found');
    return row;
  }

  async archive(user: AuthenticatedUser, id: string): Promise<void> {
    const { error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('archive_owned_property', { p_id: id });
    if (error) throwDataApiError(error);
  }

  async list(query: ListPropertiesQuery): Promise<PropertyPage> {
    validatePropertySearchBounds(query);
    const limit = query.limit ?? 20;
    let rows = this.supabase
      .getPublicClient()
      .from('properties')
      .select(publicColumns)
      .eq('status', 'available')
      .order('id')
      .limit(limit + 1);

    if (query.cursor) rows = rows.gt('id', query.cursor);
    if (query.city) rows = rows.eq('city', query.city);
    if (query.purpose) {
      const priceColumn =
        query.purpose === 'rent' ? 'rental_price_monthly' : 'sale_price';
      rows = rows.in('listing_purpose', [query.purpose, 'both']);
      if (query.minPriceJod !== undefined)
        rows = rows.gte(priceColumn, query.minPriceJod);
      if (query.maxPriceJod !== undefined)
        rows = rows.lte(priceColumn, query.maxPriceJod);
    }

    const { data, error } = await rows.returns<PropertyRow[]>();
    if (error || !data)
      throw new ServiceUnavailableException('Properties unavailable');

    const items = data.slice(0, limit).map(toPublicProperty);
    return {
      items,
      nextCursor: data.length > limit ? items[items.length - 1].id : null,
    };
  }

  async find(id: string): Promise<PublicProperty> {
    const { data, error } = await this.supabase
      .getPublicClient()
      .from('properties')
      .select(publicColumns)
      .eq('status', 'available')
      .eq('id', id)
      .maybeSingle()
      .returns<PropertyRow | null>();
    if (error) throw new ServiceUnavailableException('Properties unavailable');
    if (!data) throw new NotFoundException('Property not found');
    return toPublicProperty(data);
  }

  async createDraft(
    user: AuthenticatedUser,
    input: SavePropertyDraft,
  ): Promise<PropertyDraft> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .from('properties')
      .insert({ ...draftColumns(input), owner_id: user.id })
      .select(publicColumns)
      .single()
      .returns<PropertyRow>();
    if (error) raiseWriteError(error);
    return { ...toPublicProperty(data), status: 'draft' };
  }

  async findDraft(user: AuthenticatedUser, id: string): Promise<PropertyDraft> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .from('properties')
      .select(publicColumns)
      .eq('id', id)
      .eq('status', 'draft')
      .maybeSingle()
      .returns<PropertyRow | null>();
    if (error) throw new ServiceUnavailableException('Properties unavailable');
    if (!data) throw new NotFoundException('Property draft not found');
    return { ...toPublicProperty(data), status: 'draft' };
  }

  async replaceDraft(
    user: AuthenticatedUser,
    id: string,
    input: SavePropertyDraft,
  ): Promise<PropertyDraft> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .from('properties')
      .update(draftColumns(input))
      .eq('id', id)
      .eq('status', 'draft')
      .select(publicColumns)
      .maybeSingle()
      .returns<PropertyRow | null>();
    if (error) raiseWriteError(error);
    if (!data) throw new NotFoundException('Property draft not found');
    return { ...toPublicProperty(data), status: 'draft' };
  }

  async publish(user: AuthenticatedUser, id: string): Promise<void> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('publish_property', { property_id: id })
      .returns<boolean>();
    if (error) raiseWriteError(error);
    if (!data) throw new NotFoundException('Property draft not found');
  }
}
