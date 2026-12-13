begin;

create function public.read_notifications_through(p_through_id uuid)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  through_number bigint;
begin
  select notification_no into through_number
  from public.notifications
  where id = p_through_id and recipient_id = actor;
  if not found then
    raise exception 'Notification not found' using errcode = 'P0002';
  end if;

  update public.notifications set read_at = now()
  where recipient_id = actor and notification_no <= through_number and read_at is null;
end;
$$;

revoke all on function public.read_notifications_through(uuid) from public, anon, authenticated;
grant execute on function public.read_notifications_through(uuid) to authenticated;

commit;
