begin;

create table ajerni_internal.maintenance_photos (
  id uuid primary key default gen_random_uuid(),
  maintenance_id uuid not null references public.maintenance_requests(id) on delete cascade,
  actor_id uuid not null references public.profiles(id) on delete restrict,
  request_key uuid not null,
  source_sha256 bytea not null check (octet_length(source_sha256)=32),
  position integer not null check (position between 1 and 8),
  webp bytea not null check (octet_length(webp) between 12 and 524288),
  created_at timestamptz not null default statement_timestamp(),
  unique (maintenance_id,position),
  unique (actor_id,request_key)
);
alter table ajerni_internal.maintenance_photos enable row level security;
revoke all on ajerni_internal.maintenance_photos from public,anon,authenticated;

create function public.list_maintenance_photos(p_id uuid)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
  active boolean;
  items jsonb;
begin
  select c.status='active' into active from public.maintenance_requests r
    join public.contracts c on c.id=r.contract_id
    where r.id=p_id and auth.uid() in (c.lessor_id,c.tenant_id);
  if not found then raise exception 'Maintenance request not found' using errcode='P0002'; end if;
  select coalesce(jsonb_agg(jsonb_build_object('id',id,'position',position,'createdAt',created_at)
    order by position),'[]'::jsonb) into items
    from ajerni_internal.maintenance_photos where maintenance_id=p_id;
  return jsonb_build_object('canUpload',active and jsonb_array_length(items)<8,'items',items);
end;
$$;

create function public.read_maintenance_photo(p_id uuid,p_photo uuid)
returns text language sql stable security definer set search_path = ''
as $$
  select encode(photo.webp,'base64')
  from ajerni_internal.maintenance_photos photo
  join public.maintenance_requests r on r.id=photo.maintenance_id
  join public.contracts c on c.id=r.contract_id
  where photo.id=p_photo and r.id=p_id and auth.uid() in (c.lessor_id,c.tenant_id);
$$;

create function public.prepare_maintenance_photo(p_id uuid,p_key uuid,p_hash text)
returns uuid language plpgsql stable security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  active boolean;
  prior record;
begin
  if p_key is null or p_hash is null or p_hash !~ '^[0-9a-f]{64}$' then
    raise exception 'Invalid maintenance photo' using errcode='23514';
  end if;
  select c.status='active' into active from public.maintenance_requests r
    join public.contracts c on c.id=r.contract_id
    where r.id=p_id and actor in (c.lessor_id,c.tenant_id);
  if not found then raise exception 'Maintenance request not found' using errcode='P0002'; end if;
  select id,maintenance_id,source_sha256 into prior from ajerni_internal.maintenance_photos
    where actor_id=actor and request_key=p_key;
  if found then
    if prior.maintenance_id<>p_id or prior.source_sha256<>decode(p_hash,'hex') then
      raise exception 'Maintenance photo request key already used';
    end if;
    return prior.id;
  end if;
  if not active or (select count(*) from ajerni_internal.maintenance_photos where maintenance_id=p_id)>=8 then
    raise exception 'Maintenance photos are closed or full';
  end if;
  return null;
end;
$$;

create function public.store_maintenance_photo(p_actor uuid,p_id uuid,p_key uuid,p_hash text,p_webp text)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare
  active boolean;
  prior record;
  photo_id uuid;
  position_next integer;
  image_bytes bytea;
begin
  if p_actor is null or p_key is null or p_hash is null or p_hash !~ '^[0-9a-f]{64}$'
     or p_webp is null or char_length(p_webp)>699052 then
    raise exception 'Invalid maintenance photo' using errcode='23514';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('maintenance-photo:' || p_actor || ':' || p_key,0));
  select c.status='active' into active from public.maintenance_requests r
    join public.contracts c on c.id=r.contract_id
    where r.id=p_id and p_actor in (c.lessor_id,c.tenant_id) for share of c;
  if not found then raise exception 'Maintenance request not found' using errcode='P0002'; end if;
  perform 1 from public.maintenance_requests where id=p_id for update;
  if not found then raise exception 'Maintenance request not found' using errcode='P0002'; end if;

  select id,maintenance_id,source_sha256 into prior from ajerni_internal.maintenance_photos
    where actor_id=p_actor and request_key=p_key;
  if found then
    if prior.maintenance_id<>p_id or prior.source_sha256<>decode(p_hash,'hex') then
      raise exception 'Maintenance photo request key already used';
    end if;
    return prior.id;
  end if;
  select coalesce(max(position),0)+1 into position_next from ajerni_internal.maintenance_photos
    where maintenance_id=p_id;
  if not active or position_next>8 then raise exception 'Maintenance photos are closed or full'; end if;

  image_bytes := decode(p_webp,'base64');
  if octet_length(image_bytes) not between 12 and 524288 or
     substring(image_bytes from 1 for 4)<>decode('52494646','hex') or
     substring(image_bytes from 9 for 4)<>decode('57454250','hex') then
    raise exception 'Invalid processed image' using errcode='23514';
  end if;
  insert into ajerni_internal.maintenance_photos(maintenance_id,actor_id,request_key,source_sha256,position,webp)
    values(p_id,p_actor,p_key,decode(p_hash,'hex'),position_next,image_bytes) returning id into photo_id;
  return photo_id;
end;
$$;

revoke all on function public.list_maintenance_photos(uuid),public.read_maintenance_photo(uuid,uuid),
  public.prepare_maintenance_photo(uuid,uuid,text),public.store_maintenance_photo(uuid,uuid,uuid,text,text)
  from public,anon,authenticated;
grant execute on function public.list_maintenance_photos(uuid),public.read_maintenance_photo(uuid,uuid),
  public.prepare_maintenance_photo(uuid,uuid,text) to authenticated;
grant execute on function public.store_maintenance_photo(uuid,uuid,uuid,text,text) to service_role;

commit;
