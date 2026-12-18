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
