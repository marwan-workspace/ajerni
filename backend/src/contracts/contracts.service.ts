import type {
  LeaseRenewalStateDto,
  ProposeLeaseRenewalDto,
} from './dto/lease-renewal.dto';
import { Injectable, NotFoundException } from '@nestjs/common';
import type { AuthenticatedUser } from '../auth/supabase-auth.guard';
import { formatJod } from '../http/jod';
import type { UuidPageDto } from '../http/paging.dto';
import { throwDataApiError } from '../supabase/data-api-error';
import { SupabaseService } from '../supabase/supabase.service';
import type {
  AgreementPreviewDto,
  ContractDetailDto,
  ContractPageDto,
  ContractSummaryDto,
  ContractVersionDto,
} from './dto/contract-draft.dto';

import type { ProposeContractVersionDto } from './dto/propose-contract-version.dto';
import {
  propertyHistoryKinds,
  type PropertyHistoryDto,
  type PropertyHistoryEventDto,
} from './dto/property-history.dto';

const versionColumns =
  'id,version_no,source_offer_id,source_offer_revision,monthly_rent,start_date,end_date,created_by,created_at,agreement_preview';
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
  agreement_preview: AgreementPreviewDto | null;
};

type ListRow = ContractRow & {
  contract_versions: Pick<
    VersionRow,
    'monthly_rent' | 'start_date' | 'end_date'
  >[];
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
      row.monthly_rent === null ? null : formatJod(row.monthly_rent),
    acceptedOfferRevision: row.accepted_offer_revision,
    startsOn: row.start_date,
    endsOn: row.end_date,
    status: row.status,
    createdAt: row.created_at,
  } satisfies ContractSummaryDto;
}

function toVersion(version: VersionRow): ContractVersionDto {
  return {
    id: version.id,
    version: version.version_no,
    sourceOfferId: version.source_offer_id,
    sourceOfferRevision: version.source_offer_revision,
    monthlyRentJod: formatJod(version.monthly_rent),
    startsOn: version.start_date,
    endsOn: version.end_date,
    createdBy: version.created_by,
    createdAt: version.created_at,
    agreementPreview: version.agreement_preview,
  };
}

function parsePropertyHistory(value: unknown): PropertyHistoryDto | null {
  if (!value || typeof value !== 'object' || Array.isArray(value)) return null;
  const rawItems = (value as { items?: unknown }).items;
  if (!Array.isArray(rawItems) || rawItems.length > 20) return null;
  const items: PropertyHistoryEventDto[] = [];
  for (const entry of rawItems) {
    if (!entry || typeof entry !== 'object' || Array.isArray(entry)) {
      return null;
    }
    const candidate = entry as { kind?: unknown; recordedAt?: unknown };
    const kind = propertyHistoryKinds.find((k) => k === candidate.kind);
    if (
      !kind ||
      typeof candidate.recordedAt !== 'string' ||
      candidate.recordedAt.trim().length === 0
    ) {
      return null;
    }
    items.push({ kind, recordedAt: candidate.recordedAt });
  }
  return { items };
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
      .select(columns + ',contract_versions(monthly_rent,start_date,end_date)')
      .order('id')
      .order('version_no', {
        referencedTable: 'contract_versions',
        ascending: false,
      })
      .limit(1, { referencedTable: 'contract_versions' })
      .limit(limit + 1);
    if (query.cursor) rows = rows.gt('id', query.cursor);
    const { data, error } = await rows.returns<ListRow[]>();
    if (error || !data) throwDataApiError(error);
    return {
      items: data.slice(0, limit).map((row) => {
        // Draft revisions are append-only. Activation copies the effective terms to the contract.
        const latest = row.contract_versions[0];
        return row.status === 'draft' && row.agreement_type === 'rent' && latest
          ? summary({ ...row, ...latest })
          : summary(row);
      }),
      nextCursor: data.length > limit ? data[limit - 1].id : null,
    };
  }

  async find(user: AuthenticatedUser, id: string): Promise<ContractDetailDto> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .from('contracts')
      .select(columns + ',contract_versions(' + versionColumns + ')')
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
        .map(toVersion),
    };
  }

  async proposeVersion(
    user: AuthenticatedUser,
    contractId: string,
    requestId: string,
    input: ProposeContractVersionDto,
  ): Promise<ContractVersionDto> {
    const client = this.supabase.getUserClient(user.accessToken);
    const { data: id, error } = await client.rpc('propose_contract_version', {
      p_contract_id: contractId,
      p_expected_version: input.expectedVersionId,
      p_request_id: requestId,
      p_monthly_rent: input.monthlyRentJod,
      p_starts_on: input.startsOn,
      p_ends_on: input.endsOn ?? null,
    });
    if (error || typeof id !== 'string') throwDataApiError(error);
    const { data, error: readError } = await client
      .from('contract_versions')
      .select(versionColumns)
      .eq('contract_id', contractId)
      .eq('id', id)
      .single()
      .returns<VersionRow>();
    if (readError || !data) throwDataApiError(readError);
    return toVersion(data);
  }

  async propertyHistory(
    user: AuthenticatedUser,
    contract: string,
  ): Promise<PropertyHistoryDto> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('read_tenancy_property_history', { p_contract: contract })
      .overrideTypes<unknown, { merge: false }>();
    if (error) throwDataApiError(error);
    const history = parsePropertyHistory(data);
    if (!history) throwDataApiError(null);
    return history;
  }

  async renewal(
    user: AuthenticatedUser,
    contract: string,
  ): Promise<LeaseRenewalStateDto> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('read_lease_renewal', { p_contract: contract })
      .overrideTypes<unknown, { merge: false }>();
    if (error || !data) throwDataApiError(error);
    return data as LeaseRenewalStateDto;
  }

  async proposeRenewal(
    user: AuthenticatedUser,
    contract: string,
    request: string,
    input: ProposeLeaseRenewalDto,
  ) {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('propose_lease_renewal', {
        p_contract: contract,
        p_request: request,
        p_expected_end: input.expectedEnd,
        p_starts_on: input.startsOn,
        p_ends_on: input.endsOn,
        p_rent: input.monthlyRentJod,
      });
    if (error || typeof data !== 'string') throwDataApiError(error);
    return { id: data };
  }

  async respondToRenewal(
    user: AuthenticatedUser,
    contract: string,
    proposal: string,
    decision: 'agreed' | 'declined',
  ) {
    const { error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('respond_to_lease_renewal', {
        p_contract: contract,
        p_proposal: proposal,
        p_decision: decision,
      });
    if (error) throwDataApiError(error);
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
