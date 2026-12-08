import { Injectable } from '@nestjs/common';
import type { AuthenticatedUser } from '../auth/supabase-auth.guard';
import { throwDataApiError } from '../supabase/data-api-error';
import { SupabaseService } from '../supabase/supabase.service';
import type { DepositLedgerDto, RecordDepositDto } from './deposit-ledger.dto';

@Injectable()
export class DepositLedgerService {
  constructor(private readonly supabase: SupabaseService) {}

  async read(
    user: AuthenticatedUser,
    contractId: string,
    before?: number,
  ): Promise<DepositLedgerDto> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('read_simulated_deposit', {
        p_contract: contractId,
        p_before: before ?? null,
      })
      .overrideTypes<unknown, { merge: false }>();
    if (
      error ||
      !data ||
      typeof data !== 'object' ||
      !('contractId' in data) ||
      data.contractId !== contractId.toLowerCase() ||
      !('mode' in data) ||
      data.mode !== 'simulated'
    ) {
      throwDataApiError(error);
    }
    return data as DepositLedgerDto;
  }

  async record(
    user: AuthenticatedUser,
    contractId: string,
    key: string,
    input: RecordDepositDto,
  ): Promise<DepositLedgerDto> {
    const amount = input.amountJod;
    const [whole, fractional = ''] = amount?.split('.') ?? [];
    const fils =
      whole === undefined
        ? null
        : Number(whole) * 1000 + Number(fractional.padEnd(3, '0'));
    const { error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('record_simulated_deposit', {
        p_contract: contractId,
        p_key: key,
        p_action: input.action,
        p_expected_event: input.expectedEventId ?? null,
        p_amount_fils: fils,
        p_note: input.note ?? null,
      });
    if (error) throwDataApiError(error);
    return this.read(user, contractId);
  }
}
