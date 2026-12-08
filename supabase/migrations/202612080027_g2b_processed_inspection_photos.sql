begin;

create table ajerni_internal.inspection_photo_results (
  upload_id uuid primary key references public.inspection_evidence_uploads(id) on delete cascade,
  state text not null check (state in ('processed','rejected','expired')),
  webp bytea,
  created_at timestamptz not null default now(),
  check ((state = 'processed') = (webp is not null)),
  check (webp is null or octet_length(webp) between 12 and 524288)
);
alter table ajerni_internal.inspection_photo_results enable row level security;
revoke all on ajerni_internal.inspection_photo_results from public, anon, authenticated;

create or replace function ajerni_internal.can_upload_inspection_evidence(p_name text)
returns boolean language sql stable security definer set search_path = ''
as $$
  select storage.allow_only_operation('object.upload') and exists (
    select 1
    from public.inspection_evidence_uploads upload
    join public.inspections report on report.id = upload.inspection_id
    join public.contracts agreement on agreement.id = report.contract_id
    where upload.object_path = p_name and upload.uploader_id = (select auth.uid())
      and report.inspector_id = upload.uploader_id and agreement.status = 'active'
      and upload.uploader_id in (agreement.lessor_id, agreement.tenant_id)
      and upload.expires_at > now()
      and not exists (
        select 1 from ajerni_internal.inspection_photo_results result where result.upload_id = upload.id
      )
  )
$$;

create or replace function public.inspection_evidence_receipt(p_inspection_id uuid, p_upload_id uuid)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
  receipt jsonb;
begin
  select jsonb_build_object('id', upload.id, 'inspectionId', upload.inspection_id,
    'bucket', 'inspection-evidence-quarantine', 'objectPath', upload.object_path,
    'contentType', upload.content_type, 'expiresAt', upload.expires_at,
    'status', coalesce(result.state, case
      when agreement.status <> 'active' then 'closed'
      when upload.expires_at <= now() then 'expired'
      when exists (
        select 1 from storage.objects where bucket_id = 'inspection-evidence-quarantine' and name = upload.object_path
      ) then 'quarantined'
      else 'reserved'
    end))
  into receipt
  from public.inspection_evidence_uploads upload
  join public.inspections report on report.id = upload.inspection_id
  join public.contracts agreement on agreement.id = report.contract_id
  left join ajerni_internal.inspection_photo_results result on result.upload_id = upload.id
  where upload.id = p_upload_id and upload.inspection_id = p_inspection_id
    and upload.uploader_id = auth.uid() and upload.uploader_id in (agreement.lessor_id, agreement.tenant_id);
  if not found then raise exception 'Evidence reservation not found' using errcode = 'P0002'; end if;
  return receipt;
end;
$$;

create function public.list_inspection_photos(p_inspection_id uuid)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
  author uuid;
  active boolean;
begin
  select report.inspector_id, agreement.status = 'active' into author, active
  from public.inspections report join public.contracts agreement on agreement.id = report.contract_id
  where report.id = p_inspection_id and report.request_id is not null
    and auth.uid() in (agreement.lessor_id, agreement.tenant_id);
  if not found then raise exception 'Inspection not found' using errcode = 'P0002'; end if;
  return jsonb_build_object(
    'canUpload', active and author = auth.uid(),
    'pending', coalesce((
      select jsonb_agg(jsonb_build_object('id',upload.id,'position',upload.slot) order by upload.slot)
      from public.inspection_evidence_uploads upload
      join storage.objects raw on raw.bucket_id = 'inspection-evidence-quarantine' and raw.name = upload.object_path
      where active and author = auth.uid() and upload.inspection_id = p_inspection_id and upload.expires_at > now()
        and not exists (
          select 1 from ajerni_internal.inspection_photo_results result where result.upload_id = upload.id
        )
    ), '[]'::jsonb),
    'items', coalesce((
      select jsonb_agg(jsonb_build_object('id',upload.id,'position',upload.slot) order by upload.slot)
      from public.inspection_evidence_uploads upload
      join ajerni_internal.inspection_photo_results result on result.upload_id = upload.id
      where upload.inspection_id = p_inspection_id and result.state = 'processed'
    ), '[]'::jsonb)
  );
end;
$$;

create function public.read_inspection_photo(p_inspection_id uuid, p_id uuid)
returns text language sql stable security definer set search_path = ''
as $$
  select encode(result.webp, 'base64')
  from ajerni_internal.inspection_photo_results result
  join public.inspection_evidence_uploads upload on upload.id = result.upload_id
  join public.inspections report on report.id = upload.inspection_id
  join public.contracts agreement on agreement.id = report.contract_id
  where upload.id = p_id and report.id = p_inspection_id and result.state = 'processed'
    and auth.uid() in (agreement.lessor_id, agreement.tenant_id)
$$;

create function public.finish_inspection_photo(p_actor uuid, p_inspection_id uuid, p_id uuid, p_webp text)
returns text language plpgsql security definer set search_path = ''
as $$
declare
  agreement_status public.contract_status;
  upload public.inspection_evidence_uploads%rowtype;
  disposition text;
  image_bytes bytea;
begin
  select agreement.status into agreement_status
  from public.inspections report join public.contracts agreement on agreement.id = report.contract_id
  where report.id = p_inspection_id and report.inspector_id = p_actor
    and report.request_id is not null and p_actor in (agreement.lessor_id, agreement.tenant_id)
  for share of agreement;
  if not found then raise exception 'Inspection not found' using errcode = 'P0002'; end if;

  select * into upload from public.inspection_evidence_uploads
  where id = p_id and inspection_id = p_inspection_id and uploader_id = p_actor for update;
  if not found then raise exception 'Evidence reservation not found' using errcode = 'P0002'; end if;

  select state into disposition from ajerni_internal.inspection_photo_results where upload_id = p_id;
  if found then return disposition; end if;
  if agreement_status <> 'active' or upload.expires_at <= now() or not exists (
    select 1 from storage.objects where bucket_id = 'inspection-evidence-quarantine' and name = upload.object_path
  ) then raise exception 'Evidence upload is unavailable'; end if;

  disposition := 'rejected';
  if p_webp is not null then
    if char_length(p_webp) > 699052 then
      raise exception 'Processed image exceeds its size limit' using errcode = '23514';
    end if;
    image_bytes := decode(p_webp,'base64');
    if octet_length(image_bytes) not between 12 and 524288
      or substring(image_bytes from 1 for 4) <> decode('52494646','hex')
      or substring(image_bytes from 9 for 4) <> decode('57454250','hex') then
      raise exception 'Invalid processed image' using errcode = '23514';
    end if;
    disposition := 'processed';
  end if;
  insert into ajerni_internal.inspection_photo_results(upload_id,state,webp) values (p_id,disposition,image_bytes);
  return disposition;
end;
$$;

create function public.close_stale_inspection_photo_uploads()
returns table (object_path text) language plpgsql security definer set search_path = ''
as $$
declare
  stale record;
begin
  for stale in
    select upload.id, upload.object_path
    from public.inspection_evidence_uploads upload
    join storage.objects raw on raw.bucket_id = 'inspection-evidence-quarantine' and raw.name = upload.object_path
    where upload.expires_at <= now() or exists (
      select 1 from ajerni_internal.inspection_photo_results result where result.upload_id = upload.id
    )
    order by upload.expires_at, upload.id limit 50 for update of upload skip locked
  loop
    insert into ajerni_internal.inspection_photo_results(upload_id,state)
      values (stale.id,'expired') on conflict do nothing;
    object_path := stale.object_path;
    return next;
  end loop;
end;
$$;

revoke all on function public.list_inspection_photos(uuid), public.read_inspection_photo(uuid,uuid),
  public.finish_inspection_photo(uuid,uuid,uuid,text), public.close_stale_inspection_photo_uploads()
  from public, anon, authenticated;
grant execute on function public.list_inspection_photos(uuid), public.read_inspection_photo(uuid,uuid)
  to authenticated;
grant execute on function public.finish_inspection_photo(uuid,uuid,uuid,text), public.close_stale_inspection_photo_uploads()
  to service_role;

commit;
