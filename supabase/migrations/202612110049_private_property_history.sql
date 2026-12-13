begin;

create function public.read_tenancy_property_history(p_contract uuid)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
begin
  if not exists (
    select 1 from public.contracts
    where id = p_contract and auth.uid() in (lessor_id, tenant_id)
      and agreement_type = 'rent'
      and status not in ('draft', 'pending_signatures')
  ) then raise exception 'Tenancy not found' using errcode = 'P0002'; end if;

  return jsonb_build_object('items', coalesce((
    select jsonb_agg(
      jsonb_build_object('kind', event.kind, 'recordedAt', event.recorded_at)
      order by event.recorded_at desc, event.kind, event.id
    )
    from (
      select history.* from (
        select inspection.id, inspection.type::text as kind, review.recorded_at
        from public.inspections inspection
        join ajerni_internal.inspection_reviews review on review.inspection_id = inspection.id
        where inspection.contract_id = p_contract and inspection.request_id is not null
          and review.decision = 'acknowledged'
        union all
        select event.id, 'repair_completed', event.created_at
        from public.maintenance_events event
        join public.maintenance_requests maintenance on maintenance.id = event.maintenance_id
        where maintenance.contract_id = p_contract and event.status = 'completed'
      ) history
      order by history.recorded_at desc, history.kind, history.id
      limit 20
    ) event
  ), '[]'::jsonb));
end;
$$;

revoke all on function public.read_tenancy_property_history(uuid) from public, anon, authenticated;
grant execute on function public.read_tenancy_property_history(uuid) to authenticated;

commit;
