-- A pending proposal has a NULL decision. Both permission fields must be
-- JSON booleans, including while the other party is deciding. Keep the
-- participant check and existing function grants from migration 045.
begin;

create or replace function public.read_lease_renewal(p_contract uuid)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
  lease public.contracts%rowtype;
  renewal ajerni_internal.lease_renewal_requests%rowtype;
  within_window boolean;
begin
  select * into lease from public.contracts c
  where c.id = p_contract and auth.uid() in (c.lessor_id, c.tenant_id);
  if not found then raise exception 'Lease not found' using errcode = 'P0002'; end if;
  select * into renewal from ajerni_internal.lease_renewal_requests
  where contract_id = p_contract and base_end_date = lease.end_date
  order by created_at desc, id desc limit 1;
  within_window := ajerni_internal.renewal_window(lease);
  return jsonb_build_object(
    'canPropose', within_window and (renewal.id is null or renewal.decision is not distinct from 'declined'),
    'canRespond', within_window and coalesce(renewal.id is not null and renewal.decision is null
      and renewal.proposer_id <> auth.uid(), false),
    'proposal', case when renewal.id is not null then ajerni_internal.renewal_json(renewal) end
  );
end;
$$;

commit;
