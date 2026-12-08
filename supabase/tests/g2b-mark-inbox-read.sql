begin;

insert into auth.users(id) values
  ('be390000-0000-4000-8000-000000000001'),
  ('be390000-0000-4000-8000-000000000002');
insert into public.profiles(id, full_name, role) values
  ('be390000-0000-4000-8000-000000000001','Inbox first','tenant'),
  ('be390000-0000-4000-8000-000000000002','Inbox second','tenant');
insert into public.notifications (id, recipient_id, event_key, kind, resource_id, read_at) values
  ('be390000-0000-4000-8000-000000000011','be390000-0000-4000-8000-000000000001','mark-all:already','message_received',gen_random_uuid(),'2026-12-07T12:00:00Z'),
  ('be390000-0000-4000-8000-000000000012','be390000-0000-4000-8000-000000000001','mark-all:older','message_received',gen_random_uuid(),null),
  ('be390000-0000-4000-8000-000000000013','be390000-0000-4000-8000-000000000002','mark-all:other','message_received',gen_random_uuid(),null),
  ('be390000-0000-4000-8000-000000000014','be390000-0000-4000-8000-000000000001','mark-all:anchor','message_received',gen_random_uuid(),null),
  ('be390000-0000-4000-8000-000000000015','be390000-0000-4000-8000-000000000001','mark-all:new','message_received',gen_random_uuid(),null);

do $$
begin
  if has_function_privilege('anon', 'public.read_notifications_through(uuid)', 'execute') then
    raise exception 'Anonymous bulk acknowledgements are permitted';
  end if;
end;
$$;

set local role authenticated;
select set_config('request.jwt.claim.sub','be390000-0000-4000-8000-000000000001',true);
do $$
declare
  anchor uuid := 'be390000-0000-4000-8000-000000000014';
begin
  begin
    perform public.read_notifications_through('be390000-0000-4000-8000-000000000013');
    raise exception 'A different account supplied the acknowledgement boundary';
  exception when no_data_found then null;
  end;
  perform public.read_notifications_through(anchor);
  perform public.read_notifications_through(anchor);
end;
$$;
reset role;

do $$
begin
  if (select array_agg(event_key order by event_key) from public.notifications
      where event_key like 'mark-all:%' and read_at is null)
       is distinct from array['mark-all:new','mark-all:other']
     or (select read_at from public.notifications where event_key='mark-all:already')
       is distinct from '2026-12-07T12:00:00Z'::timestamptz then
    raise exception 'Acknowledgement crossed the snapshot or modified an existing receipt';
  end if;
end;
$$;

rollback;
