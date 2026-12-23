begin;
set local lock_timeout = '5s';

-- One coalesced inbox alert per opted-in installation. No message content.
create table ajerni_internal.inbox_devices (
  installation_id uuid primary key,
  profile_id uuid not null references public.profiles(id) on delete cascade,
  token text unique not null check (length(token) between 20 and 2048 and token ~ '^[A-Za-z0-9_:.=-]+$'),
  platform text not null check (platform in ('android','ios')),
  due_at timestamptz,
  lease uuid,
  attempts int not null default 0
);
alter table ajerni_internal.inbox_devices enable row level security;
revoke all on ajerni_internal.inbox_devices from public, anon, authenticated, service_role;
create index inbox_devices_owner on ajerni_internal.inbox_devices(profile_id);
create index inbox_devices_due on ajerni_internal.inbox_devices(due_at) where due_at is not null;

create function public.register_inbox_device(p_id uuid,p_token text,p_platform text)
returns void language plpgsql security definer set search_path='' as $$
declare actor uuid := auth.uid();
begin
  if actor is null then raise insufficient_privilege; end if;
  perform 1 from public.profiles where id=actor for update;
  if not found then raise no_data_found; end if;
  if not exists(select from ajerni_internal.inbox_devices where installation_id=p_id and profile_id=actor)
    and (select count(*) from ajerni_internal.inbox_devices where profile_id=actor)>=10 then
    raise sqlstate 'PT429';
  end if;
  insert into ajerni_internal.inbox_devices as d(installation_id,profile_id,token,platform)
  values(p_id,actor,p_token,p_platform)
  on conflict(installation_id) do update set token=excluded.token,platform=excluded.platform,
    lease=case when d.token=excluded.token then d.lease end
    where d.profile_id=actor;
  if not found then raise exception 'Registration unavailable'; end if;
exception when unique_violation then raise exception 'Registration unavailable';
end $$;

create function public.remove_inbox_device(p_id uuid)
returns void language sql security definer set search_path='' as $$
  delete from ajerni_internal.inbox_devices where installation_id=p_id and profile_id=auth.uid();
$$;

create function ajerni_internal.queue_inbox_alert()
returns trigger language plpgsql security definer set search_path='' as $$
begin
  update ajerni_internal.inbox_devices set due_at=now(),attempts=0
    where profile_id=new.recipient_id and due_at is null;
  return new;
end $$;
create trigger queue_inbox_alert after insert on public.notifications
  for each row execute function ajerni_internal.queue_inbox_alert();

create function public.claim_inbox_alert()
returns table(delivery_id uuid,device_token text) language sql security definer set search_path='' as $$
  update ajerni_internal.inbox_devices d set lease=gen_random_uuid(),
    due_at=now()+interval '2 minutes', attempts=attempts+1
  where d.installation_id=(select installation_id from ajerni_internal.inbox_devices
    where due_at<=now() order by due_at for update skip locked limit 1)
  returning d.lease,d.token;
$$;

create function public.finish_inbox_alert(p_delivery uuid,p_result text)
returns void language plpgsql security definer set search_path='' as $$
begin
  if p_result='expired' then
    delete from ajerni_internal.inbox_devices where lease=p_delivery;
  elsif p_result in ('retry','sent') then
    update ajerni_internal.inbox_devices set lease=null,
      due_at=case when p_result='retry' and attempts<5 then now()+interval '1 minute'*(1<<attempts) end
      where lease=p_delivery;
  else raise check_violation; end if;
end $$;

revoke all on function public.register_inbox_device(uuid,text,text),public.remove_inbox_device(uuid),
  ajerni_internal.queue_inbox_alert(),public.claim_inbox_alert(),public.finish_inbox_alert(uuid,text)
  from public,anon,authenticated,service_role;
grant execute on function public.register_inbox_device(uuid,text,text),public.remove_inbox_device(uuid) to authenticated;
grant execute on function public.claim_inbox_alert(),public.finish_inbox_alert(uuid,text) to service_role;
commit;
