import {
  NotFoundException,
  ServiceUnavailableException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { SupabaseService } from '../supabase/supabase.service';
import { ContractsService } from './contracts.service';

it('lists the latest draft rent and dates in one participant-scoped page', async () => {
  const supabase = new SupabaseService(
    new ConfigService({
      SUPABASE_URL: 'https://fixture.supabase.invalid',
      SUPABASE_ANON_KEY: 'public-fixture',
    }),
  );
  supabase.onModuleInit();
  const base = {
    id: 'draft',
    property_id: 'property',
    lessor_id: 'owner',
    tenant_id: 'tenant',
    offer_id: 'offer',
    agreement_type: 'rent',
    monthly_rent: 315.25,
    accepted_offer_revision: 3,
    start_date: '2027-01-01',
    end_date: '2027-12-31',
    status: 'draft',
    created_at: '2026-12-01T00:00:00Z',
    contract_versions: [
      {
        monthly_rent: 315.251,
        start_date: '2027-02-01',
        end_date: '2028-01-31',
      },
    ],
  };
  const rows = [
    base,
    {
      ...base,
      id: 'open',
      contract_versions: [{ ...base.contract_versions[0], end_date: null }],
    },
    { ...base, id: 'older', contract_versions: [] },
    { ...base, id: 'signed', status: 'active' },
    { ...base, id: 'tail' },
  ];
  const fetch = jest
    .spyOn(global, 'fetch')
    .mockImplementation(async () => Response.json(rows));
  try {
    const page = await new ContractsService(supabase).list(
      { id: 'tenant', accessToken: 'participant-fixture' },
      { cursor: 'before', limit: 4 },
    );
    expect(page.items).toHaveLength(4);
    expect(page.items[0]).toMatchObject({
      monthlyRentJod: '315.251',
      startsOn: '2027-02-01',
      endsOn: '2028-01-31',
      acceptedOfferRevision: 3,
    });
    expect(page.items[0]).not.toHaveProperty('contract_versions');
    expect(page.items[1].endsOn).toBeNull();
    for (const row of page.items.slice(2)) {
      expect(row).toMatchObject({
        monthlyRentJod: '315.250',
        startsOn: '2027-01-01',
        endsOn: '2027-12-31',
      });
    }
    expect(page.nextCursor).toBe('signed');
    expect(fetch).toHaveBeenCalledTimes(1);
    const [[url, init]] = fetch.mock.calls;
    const { pathname, searchParams } = new URL(
      url instanceof Request ? url.url : url,
    );
    expect(pathname).toBe('/rest/v1/contracts');
    expect(new Headers(init?.headers).get('authorization')).toBe(
      'Bearer participant-fixture',
    );
    expect(searchParams.get('id')).toBe('gt.before');
    expect(searchParams.get('limit')).toBe('5');
    expect(searchParams.get('order')).toBe('id.asc');
    expect(searchParams.get('select')).toContain(
      'contract_versions(monthly_rent,start_date,end_date)',
    );
    expect(searchParams.get('contract_versions.order')).toBe('version_no.desc');
    expect(searchParams.get('contract_versions.limit')).toBe('1');
  } finally {
    fetch.mockRestore();
  }
});

describe('ContractsService.propertyHistory', () => {
  function createSupabase() {
    const supabase = new SupabaseService(
      new ConfigService({
        SUPABASE_URL: 'https://fixture.supabase.invalid',
        SUPABASE_ANON_KEY: 'public-fixture',
      }),
    );
    supabase.onModuleInit();
    return supabase;
  }

  it('redacts unexpected fields and forwards caller token for property history', async () => {
    const supabase = createSupabase();
    const fetch = jest.spyOn(global, 'fetch').mockResolvedValueOnce(
      Response.json({
        propertyId: 'property-private',
        tenantId: 'tenant-private',
        items: [
          {
            kind: 'check_out',
            recordedAt: '2026-12-10T10:00:00.000Z',
            note: 'Private inspection note',
            inspectorId: 'owner-private',
            findings: [{ room: 'Hall', condition: 'wear' }],
          },
          {
            kind: 'repair_completed',
            recordedAt: '2026-12-09T09:00:00.000Z',
            actorId: 'owner-private',
          },
        ],
      }),
    );
    try {
      const history = await new ContractsService(supabase).propertyHistory(
        { id: 'tenant', accessToken: 'participant-fixture' },
        '11111111-1111-4111-8111-111111111111',
      );
      expect(history).toEqual({
        items: [
          { kind: 'check_out', recordedAt: '2026-12-10T10:00:00.000Z' },
          { kind: 'repair_completed', recordedAt: '2026-12-09T09:00:00.000Z' },
        ],
      });
      expect(Object.keys(history)).toEqual(['items']);
      expect(Object.keys(history.items[0])).toEqual(['kind', 'recordedAt']);
      expect(fetch).toHaveBeenCalledTimes(1);
      const [[url, init]] = fetch.mock.calls;
      const parsed = new URL(url instanceof Request ? url.url : String(url));
      expect(parsed.pathname).toBe('/rest/v1/rpc/read_tenancy_property_history');
      expect(new Headers(init?.headers).get('authorization')).toBe(
        'Bearer participant-fixture',
      );
      expect(
        JSON.parse(typeof init?.body === 'string' ? init.body : '{}'),
      ).toEqual({
        p_contract: '11111111-1111-4111-8111-111111111111',
      });
    } finally {
      fetch.mockRestore();
    }
  });

  it.each([
    ['unallowlisted kind', { items: [{ kind: 'disagreed', recordedAt: '2026-12-10T10:00:00.000Z' }] }],
    ['blank timestamp', { items: [{ kind: 'check_in', recordedAt: '   ' }] }],
    ['missing items array', { events: [] }],
    [
      'more than 20 items',
      {
        items: Array.from({ length: 21 }, (_, idx) => ({
          kind: 'routine',
          recordedAt: `2026-12-10T10:${String(idx).padStart(2, '0')}:00.000Z`,
        })),
      },
    ],
  ])('fails closed when RPC payload has %s', async (_label, payload) => {
    const supabase = createSupabase();
    const fetch = jest
      .spyOn(global, 'fetch')
      .mockResolvedValueOnce(Response.json(payload));
    try {
      await expect(
        new ContractsService(supabase).propertyHistory(
          { id: 'tenant', accessToken: 'participant-fixture' },
          '11111111-1111-4111-8111-111111111111',
        ),
      ).rejects.toBeInstanceOf(ServiceUnavailableException);
    } finally {
      fetch.mockRestore();
    }
  });

  it('maps P0002 to NotFoundException for unauthorized property history reads', async () => {
    const supabase = createSupabase();
    const fetch = jest.spyOn(global, 'fetch').mockResolvedValueOnce(
      Response.json(
        { code: 'P0002', message: 'Tenancy not found' },
        { status: 400 },
      ),
    );
    try {
      await expect(
        new ContractsService(supabase).propertyHistory(
          { id: 'outsider', accessToken: 'outsider-fixture' },
          '11111111-1111-4111-8111-111111111111',
        ),
      ).rejects.toBeInstanceOf(NotFoundException);
    } finally {
      fetch.mockRestore();
    }
  });
});
