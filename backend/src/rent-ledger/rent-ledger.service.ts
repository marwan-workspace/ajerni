import { Injectable, NotFoundException } from '@nestjs/common';
import type { AuthenticatedUser } from '../auth/supabase-auth.guard';
import { formatJod } from '../http/jod';
import { throwDataApiError } from '../supabase/data-api-error';
import { SupabaseService } from '../supabase/supabase.service';
import type {
  CreateRentCharge,
  RentCharge,
  RentChargeEvent,
  RentLedgerPage,
  RentLedgerQuery,
} from './rent-ledger.dto';

const columns =
  'id,contract_id,created_by,due_on,amount_jod,created_at,rent_charge_events(id,actor_id,action,payment_method,created_at)';
type LedgerRow = {
  id: string;
  contract_id: string;
  created_by: string;
  due_on: string;
  amount_jod: number;
  created_at: string;
  rent_charge_events: {
    id: string;
    actor_id: string;
    action: RentChargeEvent['action'];
    payment_method: RentChargeEvent['paymentMethod'];
    created_at: string;
  }[];
};

// Nested events can arrive in either order, including when timestamps tie.
const eventOrder: Record<RentChargeEvent['action'], number> = {
  payment_simulated: 0,
  reconciled: 1,
};

function charge(row: LedgerRow): RentCharge {
  const events = row.rent_charge_events
    .map(({ id, actor_id, action, payment_method, created_at }) => ({
      id,
      actorId: actor_id,
      action,
      paymentMethod: payment_method,
      createdAt: created_at,
    }))
    .sort((a, b) => eventOrder[a.action] - eventOrder[b.action]);
  return {
    id: row.id,
    contractId: row.contract_id,
    createdBy: row.created_by,
    dueOn: row.due_on,
    amount: { amount: formatJod(row.amount_jod), currency: 'JOD' },
    mode: 'simulated',
    status: events.at(-1)?.action ?? 'due',
    createdAt: row.created_at,
    events,
  };
}

@Injectable()
export class RentLedgerService {
  constructor(private readonly supabase: SupabaseService) {}

  async list(
    user: AuthenticatedUser,
    query: RentLedgerQuery,
  ): Promise<RentLedgerPage> {
    const client = this.supabase.getUserClient(user.accessToken);
    const { data: contract, error: contractError } = await client
      .from('contracts')
      .select('id')
      .eq('id', query.contractId)
      .maybeSingle();
    if (contractError) throwDataApiError(contractError);
    if (!contract) throw new NotFoundException();
    const limit = query.limit ?? 20;
    let rows = client
      .from('rent_charges')
      .select(columns)
      .eq('contract_id', query.contractId)
      .order('id')
      .limit(limit + 1);
    if (query.cursor) rows = rows.gt('id', query.cursor);
    const { data, error } = await rows.returns<LedgerRow[]>();
    if (error || !data) throwDataApiError(error);
    return {
      items: data.slice(0, limit).map(charge),
      nextCursor: data.length > limit ? data[limit - 1].id : null,
    };
  }

  async find(user: AuthenticatedUser, id: string): Promise<RentCharge> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .from('rent_charges')
      .select(columns)
      .eq('id', id)
      .maybeSingle()
      .returns<LedgerRow | null>();
    if (error) throwDataApiError(error);
    if (!data) throw new NotFoundException();
    return charge(data);
  }

  async create(
    user: AuthenticatedUser,
    key: string,
    input: CreateRentCharge,
  ): Promise<RentCharge> {
    const { data, error } = await this.supabase
      .getUserClient(user.accessToken)
      .rpc('create_rent_charge', {
        p_contract: input.contractId,
        p_key: key,
        p_due_on: input.dueOn,
      });
    if (error || typeof data !== 'string') throwDataApiError(error);
    return this.find(user, data);
  }

  async record(
    user: AuthenticatedUser,
    id: string,
    key: string,
    action: RentChargeEvent['action'] | 'cliq_demo',
  ): Promise<RentCharge> {
    const client = this.supabase.getUserClient(user.accessToken);
    const args = { p_id: id, p_key: key };
    const { error } =
      action === 'cliq_demo'
        ? await client.rpc('record_cliq_demo_payment', args)
        : await client.rpc('record_simulated_rent_event', {
            ...args,
            p_action: action,
          });
    if (error) throwDataApiError(error);
    return this.find(user, id);
  }
}
