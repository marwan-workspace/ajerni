begin;

-- Reject unusable revisions before a participant can review or sign them.
-- The activation command independently repeats the checks under lock.
create function ajerni_internal.guard_renewal_revision()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare
  renewal_id uuid;
  predecessor_end date;
begin
  select renewal_request_id into renewal_id from public.contracts where id = new.contract_id;
  if renewal_id is null then return new; end if;

  select predecessor.end_date into predecessor_end
    from ajerni_internal.lease_renewal_requests r
    join public.contracts predecessor on predecessor.id = r.contract_id
    join public.contracts successor on successor.id = new.contract_id
    where r.id = renewal_id and r.decision = 'agreed'
      and predecessor.status = 'active' and predecessor.end_date = r.base_end_date
      and predecessor.property_id = successor.property_id
      and predecessor.lessor_id = successor.lessor_id
      and predecessor.tenant_id = successor.tenant_id
      and predecessor.offer_id = new.source_offer_id
      and predecessor.accepted_offer_revision = new.source_offer_revision
    for share of predecessor;
  if not found then raise exception 'The original lease changed'; end if;
  if new.start_date <= predecessor_end then
    raise exception 'Renewal overlaps the original lease' using errcode = '23514';
  end if;
  return new;
end;
$$;

revoke all on function ajerni_internal.guard_renewal_revision() from public, anon, authenticated, service_role;
create trigger contract_versions_guard_renewal
  before insert on public.contract_versions for each row execute function ajerni_internal.guard_renewal_revision();

commit;
