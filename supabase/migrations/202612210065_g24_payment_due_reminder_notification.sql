begin;

alter table public.notifications drop constraint notifications_kind_check;
alter table public.notifications add constraint notifications_kind_check check (kind in (
  'offer_received','offer_countered','offer_accepted','offer_rejected','offer_withdrawn',
  'message_received','viewing_requested','viewing_confirmed','viewing_declined',
  'viewing_cancelled','viewing_reminder','contract_version_reviewed','maintenance_requested',
  'maintenance_acknowledged','maintenance_scheduled','maintenance_completed','saved_search_match',
  'lease_expiry_reminder','demo_tenancy_active','demo_renewal_draft','renewal_proposed','renewal_responded',
  'payment_due_reminder'
));

-- A rent charge is created once per month by the lessor (see
-- create_rent_charge); tell the tenant it's due, same as any other
-- private-inbox event.
create function ajerni_internal.notify_rent_charge_due()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  insert into public.notifications (recipient_id, event_key, kind, resource_id)
  select c.tenant_id, 'rent-charge:' || new.id::text, 'payment_due_reminder', new.id
  from public.contracts c where c.id = new.contract_id
  on conflict (event_key) do nothing;
  return new;
end;
$$;

revoke all on function ajerni_internal.notify_rent_charge_due() from public, anon, authenticated;

create trigger inbox_rent_charge_due after insert on public.rent_charges
  for each row execute function ajerni_internal.notify_rent_charge_due();

-- Gate the new kind through the same preference-check trigger as the other
-- optional deliveries.
create or replace function ajerni_internal.apply_notification_preferences()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare
  allowed boolean;
begin
  select case new.kind
    when 'viewing_reminder' then viewing_reminders
    when 'payment_due_reminder' then payment_due_reminders
    else saved_search_alerts
  end
  into allowed from ajerni_internal.notification_preferences
  where profile_id = new.recipient_id;
  if allowed is false then return null; end if;
  return new;
end;
$$;

drop trigger inbox_optional_delivery on public.notifications;
create trigger inbox_optional_delivery before insert on public.notifications
  for each row when (new.kind in ('viewing_reminder', 'saved_search_match', 'payment_due_reminder'))
  execute function ajerni_internal.apply_notification_preferences();

commit;
