import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import type { AuthenticatedUser } from '../auth/supabase-auth.guard';
import { formatJod } from '../http/jod';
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
import type {
  OwnedListingDiscovery,
  OwnedListingSpecs,
} from './dto/listing-discovery.dto';
import { DealHome } from './dto/deal-home.dto';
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
  cover_photo_id?: string | null;
  neighborhood?: string | null;
  amenities?: string[];
  latitude_e2?: number | null;
  longitude_e2?: number | null;
  bedrooms?: number | null;
  bathrooms?: number | null;
  area_sqm?: number | null;
  property_type?: PublicProperty['propertyType'] | null;
};

type OwnedPropertyRow = PropertyRow & {
  address_line: string;
  status: OwnedProperty['status'];
};

function jod(value: number | null): JodPrice | null {
  return value === null ? null : { amount: formatJod(value), currency: 'JOD' };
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
    ...(row.cover_photo_id ? { coverPhotoId: row.cover_photo_id } : {}),
    ...(row.neighborhood ? { neighborhood: row.neighborhood } : {}),
    ...(row.amenities?.length ? { amenities: row.amenities } : {}),
    ...(row.latitude_e2 != null && row.longitude_e2 != null
      ? {
          mapPin: {
            latitudeE2: row.latitude_e2,
            longitudeE2: row.longitude_e2,
          },
        }
      : {}),
    ...(row.bedrooms != null ? { bedrooms: row.bedrooms } : {}),
    ...(row.bathrooms != null ? { bathrooms: row.bathrooms } : {}),
    ...(row.area_sqm != null ? { areaSqm: row.area_sqm } : {}),
    ...(row.property_type ? { propertyType: row.property_type } : {}),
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
      .rpc('read_owned_properties_with_covers', {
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

  async dealHome(user: AuthenticatedUser, id: string): Promise<DealHome> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('read_deal_home', { p_property_id: id });
    if (error) throwDataApiError(error);
    if (!data) throw new NotFoundException('Home not found');
    const { monthlyRent, ...home } = data as Omit<DealHome, 'monthlyRent'> & {
      monthlyRent: number | null;
    };
    const rent = jod(monthlyRent);
    return {
      ...(Object.fromEntries(
        Object.entries(home).filter(([, value]) => value !== null),
      ) as typeof home),
      ...(rent ? { monthlyRent: rent } : {}),
    };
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

  async markRented(user: AuthenticatedUser, id: string): Promise<void> {
    const { error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('mark_owned_property_rented', { p_id: id });
    if (error) throwDataApiError(error);
  }

  async unpublish(user: AuthenticatedUser, id: string): Promise<void> {
    const { error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('unpublish_owned_property', { p_id: id });
    if (error) throwDataApiError(error);
  }

  async unarchive(user: AuthenticatedUser, id: string): Promise<void> {
    const { error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('unarchive_owned_property', { p_id: id });
    if (error) throwDataApiError(error);
  }

  async list(query: ListPropertiesQuery): Promise<PropertyPage> {
    validatePropertySearchBounds(query);
    const limit = query.limit ?? 20;
    const data = await this.publicDiscovery(query, limit + 1);
    const items = data.slice(0, limit).map(toPublicProperty);
    return {
      items,
      nextCursor: data.length > limit ? items[items.length - 1].id : null,
    };
  }

  async find(id: string): Promise<PublicProperty> {
    const [data] = await this.publicDiscovery({}, 1, id);
    if (!data) throw new NotFoundException('Property not found');
    return toPublicProperty(data);
  }

  private async publicDiscovery(
    query: ListPropertiesQuery,
    limit: number,
    id?: string,
  ): Promise<PropertyRow[]> {
    const { data, error } = await this.supabase
      .getPublicClient()
      .rpc('search_listing_cards_v2', {
        p_id: id ?? null,
        p_cursor: query.cursor ?? null,
        p_limit: limit,
        p_city: query.city ?? null,
        p_purpose: query.purpose ?? null,
        p_min: query.minPriceJod ?? null,
        p_max: query.maxPriceJod ?? null,
        p_neighborhood: query.neighborhood ?? null,
        p_amenities: query.amenities?.split(',') ?? null,
        p_center_latitude_e2: query.centerLatitudeE2 ?? null,
        p_center_longitude_e2: query.centerLongitudeE2 ?? null,
        p_radius_km: query.radiusKm ?? null,
        p_min_bedrooms: query.minBedrooms ?? null,
        p_min_bathrooms: query.minBathrooms ?? null,
        p_min_area_sqm: query.minAreaSqm ?? null,
        p_max_area_sqm: query.maxAreaSqm ?? null,
        p_property_type: query.propertyType ?? null,
      })
      .returns<PropertyRow[]>();
    if (error || !Array.isArray(data)) throwDataApiError(error);
    return data;
  }

  async ownedDiscovery(
    user: AuthenticatedUser,
    id: string,
  ): Promise<OwnedListingDiscovery> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('read_owned_listing_discovery', { p_id: id })
      .overrideTypes<unknown, { merge: false }>();
    if (
      error ||
      !data ||
      typeof data !== 'object' ||
      !('amenities' in data) ||
      !Array.isArray(data.amenities)
    )
      throwDataApiError(error);
    return data as OwnedListingDiscovery;
  }

  async saveOwnedDiscovery(
    user: AuthenticatedUser,
    id: string,
    input: OwnedListingDiscovery,
  ): Promise<void> {
    const { error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('set_owned_listing_discovery', {
        p_id: id,
        p_neighborhood: input.neighborhood ?? null,
        p_amenities: input.amenities,
        p_latitude_e2: input.latitudeE2 ?? null,
        p_longitude_e2: input.longitudeE2 ?? null,
      });
    if (error) throwDataApiError(error);
  }

  async ownedSpecs(
    user: AuthenticatedUser,
    id: string,
  ): Promise<OwnedListingSpecs> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('read_owned_listing_specs', { p_id: id })
      .overrideTypes<unknown, { merge: false }>();
    if (error || !data || typeof data !== 'object') throwDataApiError(error);
    const record = data as Record<string, unknown>;
    return {
      bedrooms: typeof record.bedrooms === 'number' ? record.bedrooms : null,
      bathrooms: typeof record.bathrooms === 'number' ? record.bathrooms : null,
      areaSqm: typeof record.areaSqm === 'number' ? record.areaSqm : null,
      propertyType:
        typeof record.propertyType === 'string'
          ? (record.propertyType as OwnedListingSpecs['propertyType'])
          : null,
    };
  }

  async saveOwnedSpecs(
    user: AuthenticatedUser,
    id: string,
    input: OwnedListingSpecs,
  ): Promise<void> {
    const { error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('set_owned_listing_specs', {
        p_id: id,
        p_bedrooms: input.bedrooms ?? null,
        p_bathrooms: input.bathrooms ?? null,
        p_area_sqm: input.areaSqm ?? null,
        p_property_type: input.propertyType ?? null,
      });
    if (error) throwDataApiError(error);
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
    if (error) throwDataApiError(error);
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
    if (error) throwDataApiError(error);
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
    if (error) throwDataApiError(error);
    if (!data) throw new NotFoundException('Property draft not found');
    return { ...toPublicProperty(data), status: 'draft' };
  }

  async publish(user: AuthenticatedUser, id: string): Promise<void> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('publish_property', { property_id: id })
      .returns<boolean>();
    if (error) throwDataApiError(error);
    if (!data) throw new NotFoundException('Property draft not found');
  }
}
