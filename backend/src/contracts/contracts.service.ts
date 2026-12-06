import { Injectable, NotFoundException } from '@nestjs/common';
import type { AuthenticatedUser } from '../auth/supabase-auth.guard';
import type { UuidPageDto } from '../http/paging.dto';
import { throwDataApiError } from '../supabase/data-api-error';
import { SupabaseService } from '../supabase/supabase.service';
import type {
  ContractDetailDto,
  ContractPageDto,
  ContractSummaryDto,
} from './dto/contract-draft.dto';

const columns =
  'id,property_id,lessor_id,tenant_id,offer_id,agreement_type,monthly_rent,accepted_offer_revision,start_date,end_date,status,created_at';
type ContractRow = {
  id: string;
  property_id: string;
  lessor_id: string;
  tenant_id: string;
  offer_id: string | null;
  agreement_type: ContractSummaryDto['agreementType'];
  monthly_rent: number | null;
  accepted_offer_revision: number | null;
  start_date: string;
  end_date: string | null;
  status: ContractSummaryDto['status'];
  created_at: string;
};
type VersionRow = {
  id: string;
  version_no: number;
  source_offer_id: string;
  source_offer_revision: number;
  monthly_rent: number;
  start_date: string;
  end_date: string | null;
  created_by: string;
  created_at: string;
};

function summary(row: ContractRow) {
  return {
    id: row.id,
    propertyId: row.property_id,
    lessorId: row.lessor_id,
    tenantId: row.tenant_id,
    offerId: row.offer_id,
    agreementType: row.agreement_type,
    monthlyRentJod:
      row.monthly_rent === null ? null : row.monthly_rent.toFixed(2) + '0',
    acceptedOfferRevision: row.accepted_offer_revision,
    startsOn: row.start_date,
    endsOn: row.end_date,
    status: row.status,
    createdAt: row.created_at,
  } satisfies ContractSummaryDto;
}

@Injectable()
export class ContractsService {
  constructor(private readonly supabase: SupabaseService) {}

  async list(
    user: AuthenticatedUser,
    query: UuidPageDto,
  ): Promise<ContractPageDto> {
    const limit = query.limit ?? 20;
    let rows = this.supabase
      .getUserClient(user.accessToken)
      .from('contracts')
      .select(columns)
      .order('id')
      .limit(limit + 1);
    if (query.cursor) rows = rows.gt('id', query.cursor);
    const { data, error } = await rows.returns<ContractRow[]>();
    if (error || !data) throwDataApiError(error);
    return {
      items: data.slice(0, limit).map(summary),
      nextCursor: data.length > limit ? data[limit - 1].id : null,
    };
  }

  async find(user: AuthenticatedUser, id: string): Promise<ContractDetailDto> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .from('contracts')
      .select(
        columns +
          ',contract_versions(id,version_no,source_offer_id,source_offer_revision,monthly_rent,start_date,end_date,created_by,created_at)',
      )
      .eq('id', id)
      .maybeSingle()
      .returns<(ContractRow & { contract_versions: VersionRow[] }) | null>();
    if (error) throwDataApiError(error);
    if (!data) throw new NotFoundException('Contract not found');
    const { contract_versions: versions, ...row } = data;
    return {
      ...summary(row),
      versions: versions
        .sort((a, b) => a.version_no - b.version_no)
        .map((version) => ({
          id: version.id,
          version: version.version_no,
          sourceOfferId: version.source_offer_id,
          sourceOfferRevision: version.source_offer_revision,
          monthlyRentJod: version.monthly_rent.toFixed(2) + '0',
          startsOn: version.start_date,
          endsOn: version.end_date,
          createdBy: version.created_by,
          createdAt: version.created_at,
        })),
    };
  }

  async draft(
    user: AuthenticatedUser,
    offerId: string,
  ): Promise<ContractDetailDto> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('draft_contract_from_offer', { p_offer_id: offerId });
    if (error || typeof data !== 'string') throwDataApiError(error);
    return this.find(user, data);
  }
}
