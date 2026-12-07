import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
  ServiceUnavailableException,
} from '@nestjs/common';
import type { AuthenticatedUser } from '../auth/supabase-auth.guard';
import { SupabaseService } from '../supabase/supabase.service';
import { offerStatuses } from './dto/offer.dto';
import type {
  ListOffersQueryDto,
  OfferCommandDto,
  OfferDetailDto,
  OfferPageDto,
  OfferSummaryDto,
  OfferTermsDto,
} from './dto/offer.dto';

const columns =
  'id,property_id,bidder_id,lessor_id,status,current_revision,accepted_revision';

type OfferRow = {
  id: string;
  property_id: string;
  bidder_id: string;
  lessor_id: string;
  status: OfferCommandDto['status'];
  current_revision: number;
  accepted_revision: number | null;
};

type RevisionRow = {
  revision: number;
  proposer_id: string;
  monthly_rent: number;
  starts_on: string;
  ends_on: string | null;
  notes: string | null;
  created_at: string;
};

type OfferAction =
  | { action: 'create'; propertyId: string; terms: OfferTermsDto }
  | {
      action: 'counter';
      offerId: string;
      revision: number;
      terms: OfferTermsDto;
    }
  | {
      action: 'accept' | 'reject' | 'withdraw';
      offerId: string;
      revision: number;
    };

function commandResult(value: unknown): OfferCommandDto | null {
  if (!value || typeof value !== 'object') return null;
  const result: Partial<Record<keyof OfferCommandDto, unknown>> = value;
  const status = offerStatuses.find((candidate) => candidate === result.status);
  if (
    typeof result.id !== 'string' ||
    !status ||
    typeof result.revision !== 'number' ||
    (result.acceptedRevision !== null &&
      typeof result.acceptedRevision !== 'number')
  )
    return null;
  return {
    id: result.id,
    status,
    revision: result.revision,
    acceptedRevision: result.acceptedRevision,
  };
}

function summary(row: OfferRow) {
  return {
    id: row.id,
    propertyId: row.property_id,
    bidderId: row.bidder_id,
    lessorId: row.lessor_id,
    status: row.status,
    revision: row.current_revision,
    acceptedRevision: row.accepted_revision,
  } satisfies OfferSummaryDto;
}

@Injectable()
export class OffersService {
  constructor(private readonly supabase: SupabaseService) {}

  async list(
    user: AuthenticatedUser,
    query: ListOffersQueryDto,
  ): Promise<OfferPageDto> {
    const limit = query.limit ?? 20;
    let rows = this.supabase
      .getUserClient(user.accessToken)
      .from('rental_offers')
      .select(columns)
      .order('id')
      .limit(limit + 1);
    if (query.cursor) rows = rows.gt('id', query.cursor);
    const { data, error } = await rows.returns<OfferRow[]>();
    if (error || !data)
      throw new ServiceUnavailableException('Offers unavailable');
    return {
      items: data.slice(0, limit).map(summary),
      nextCursor: data.length > limit ? data[limit - 1].id : null,
    };
  }

  async find(user: AuthenticatedUser, id: string): Promise<OfferDetailDto> {
    // A joined PostgREST select keeps the summary and revisions in one snapshot.
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .from('rental_offers')
      .select(
        columns +
          ',offer_revisions!offer_revisions_offer_id_fkey(revision,proposer_id,monthly_rent,starts_on,ends_on,notes,created_at)',
      )
      .eq('id', id)
      .maybeSingle()
      .returns<(OfferRow & { offer_revisions: RevisionRow[] }) | null>();
    if (error) throw new ServiceUnavailableException('Offers unavailable');
    if (!data) throw new NotFoundException('Offer not found');
    const { offer_revisions: revisions, ...row } = data;
    return {
      ...summary(row),
      revisions: revisions
        .sort((a, b) => a.revision - b.revision)
        .map((revision) => ({
          revision: revision.revision,
          proposerId: revision.proposer_id,
          monthlyRentJod: revision.monthly_rent.toFixed(2) + '0',
          startsOn: revision.starts_on,
          endsOn: revision.ends_on,
          notes: revision.notes,
          createdAt: revision.created_at,
        })),
    };
  }

  async command(
    user: AuthenticatedUser,
    requestId: string,
    command: OfferAction,
  ): Promise<OfferCommandDto> {
    const terms = 'terms' in command ? command.terms : undefined;
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('write_rental_offer', {
        p_request_id: requestId,
        p_action: command.action,
        p_property_id: command.action === 'create' ? command.propertyId : null,
        p_offer_id: command.action === 'create' ? null : command.offerId,
        p_expected_revision:
          command.action === 'create' ? null : command.revision,
        p_monthly_rent: terms?.monthlyRentJod ?? null,
        p_starts_on: terms?.startsOn ?? null,
        p_ends_on: terms?.endsOn ?? null,
        p_notes: terms?.notes ?? null,
      });
    const result = !error ? commandResult(data) : null;
    if (result) return result;
    switch (error?.code) {
      case '23514':
        throw new BadRequestException('Invalid offer terms');
      case '42501':
        throw new ForbiddenException('Offer action not permitted');
      case 'P0002':
        throw new NotFoundException('Offer or listing not found');
      case 'P0001':
        throw new ConflictException('Offer state or idempotency conflict');
      default:
        throw new ServiceUnavailableException('Offers unavailable');
    }
  }
}
