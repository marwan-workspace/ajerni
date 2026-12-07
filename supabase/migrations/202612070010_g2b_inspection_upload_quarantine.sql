begin;

-- Requires Supabase Storage, including storage.allow_only_operation(text).
-- Stop on a conflicting bucket rather than changing an existing bucket.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('inspection-evidence-quarantine', 'inspection-evidence-quarantine', false,
  5242880, array['image/jpeg','image/png']);

create table public.inspection_evidence_uploads (
  id uuid primary key default gen_random_uuid(),
  inspection_id uuid not null references public.inspections(id) on delete restrict,
  uploader_id uuid not null references public.profiles(id) on delete restrict,
  request_id uuid not null,
  slot smallint not null check (slot between 1 and 8),
  content_type text not null check (content_type in ('image/jpeg','image/png')),
  object_path text generated always as (inspection_id::text || '/' || id::text ||
    case when content_type = 'image/jpeg' then '.jpg' else '.png' end) stored unique,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null check (expires_at > created_at),
  unique (uploader_id, request_id),
  unique (inspection_id, slot)
);

alter table public.inspection_evidence_uploads enable row level security;
revoke all on public.inspection_evidence_uploads from public, anon, authenticated;

-- The restrictive policies also narrow existing permissive policies on Storage.
-- They leave all other buckets unchanged and do not expose evidence for download.
create policy inspection_evidence_hide_bucket on storage.buckets
  as restrictive for all to public
  using (id <> 'inspection-evidence-quarantine')
  with check (id <> 'inspection-evidence-quarantine');
create policy inspection_evidence_hide_objects on storage.objects
  as restrictive for select to public using (bucket_id <> 'inspection-evidence-quarantine');
create policy inspection_evidence_no_overwrites on storage.objects
  as restrictive for update to public
  using (bucket_id <> 'inspection-evidence-quarantine')
  with check (bucket_id <> 'inspection-evidence-quarantine');
create policy inspection_evidence_no_deletes on storage.objects
  as restrictive for delete to public using (bucket_id <> 'inspection-evidence-quarantine');

create function ajerni_internal.can_upload_inspection_evidence(p_name text)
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
  )
$$;

-- The policy has to be executable for any role checking an INSERT against
-- unrelated buckets too. Keep the boolean helper outside the public API schema.
grant execute on function ajerni_internal.can_upload_inspection_evidence(text) to public;
create policy inspection_evidence_scoped_upload on storage.objects
  as restrictive for insert to public with check (
    bucket_id <> 'inspection-evidence-quarantine'
    or ajerni_internal.can_upload_inspection_evidence(name)
  );
create policy inspection_evidence_authenticated_upload on storage.objects
  for insert to authenticated with check (bucket_id = 'inspection-evidence-quarantine');

create function public.reserve_inspection_evidence(
  p_inspection_id uuid, p_request_id uuid, p_content_type text
) returns uuid language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  report public.inspections%rowtype;
  agreement public.contracts%rowtype;
  upload public.inspection_evidence_uploads%rowtype;
  free_slot smallint;
begin
  select * into report from public.inspections
    where id = p_inspection_id and inspector_id = actor and request_id is not null;
  if not found then raise exception 'Inspection not found' using errcode = 'P0002'; end if;
  select * into agreement from public.contracts
    where id = report.contract_id and actor in (lessor_id, tenant_id) for share;
  if not found then raise exception 'Inspection not found' using errcode = 'P0002'; end if;
  perform 1 from public.inspections where id = report.id for update;
  if not found then raise exception 'Inspection not found' using errcode = 'P0002'; end if;
  if p_request_id is null or p_content_type is null or p_content_type not in ('image/jpeg','image/png') then
    raise exception 'Invalid image reservation' using errcode = '23514';
  end if;

  perform pg_advisory_xact_lock(hashtextextended('inspection-upload:' || actor::text || ':' || p_request_id::text, 0));
  select * into upload from public.inspection_evidence_uploads
    where uploader_id = actor and request_id = p_request_id;
  if found then
    if upload.inspection_id <> report.id or upload.content_type <> p_content_type then
      raise exception 'Request key already used';
    end if;
    if agreement.status = 'active' and upload.expires_at <= now() and not exists (
      select 1 from storage.objects where bucket_id = 'inspection-evidence-quarantine' and name = upload.object_path
    ) then
      update public.inspection_evidence_uploads set expires_at = now() + interval '15 minutes' where id = upload.id;
    end if;
    return upload.id;
  end if;
  if agreement.status <> 'active' then raise exception 'Inspection is closed to new evidence'; end if;
  select min(candidate)::smallint into free_slot from generate_series(1, 8) as slots(candidate)
    where not exists (
      select 1 from public.inspection_evidence_uploads where inspection_id = report.id and slot = candidate
    );
  if free_slot is null then raise exception 'Inspection evidence slot limit reached'; end if;

  insert into public.inspection_evidence_uploads
    (inspection_id, uploader_id, request_id, slot, content_type, expires_at)
  values (report.id, actor, p_request_id, free_slot, p_content_type, now() + interval '15 minutes')
  on conflict (inspection_id, slot) do nothing returning * into upload;
  if not found then raise exception 'Inspection evidence slots changed'; end if;
  return upload.id;
end;
$$;

create function public.inspection_evidence_receipt(p_inspection_id uuid, p_upload_id uuid)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  upload public.inspection_evidence_uploads%rowtype;
  agreement_status public.contract_status;
  state text;
begin
  select u.* into upload
  from public.inspection_evidence_uploads u
  join public.inspections report on report.id = u.inspection_id
  join public.contracts agreement on agreement.id = report.contract_id
  where u.id = p_upload_id and u.inspection_id = p_inspection_id
    and u.uploader_id = actor and actor in (agreement.lessor_id, agreement.tenant_id);
  if not found then raise exception 'Evidence reservation not found' using errcode = 'P0002'; end if;
  select agreement.status into strict agreement_status from public.inspections report
  join public.contracts agreement on agreement.id = report.contract_id where report.id = p_inspection_id;

  state := case
    when exists (select 1 from storage.objects where bucket_id = 'inspection-evidence-quarantine' and name = upload.object_path)
      then 'quarantined'
    when agreement_status <> 'active' then 'closed'
    when upload.expires_at <= now() then 'expired'
    else 'reserved'
  end;
  return jsonb_build_object(
    'id', upload.id, 'inspectionId', upload.inspection_id, 'bucket', 'inspection-evidence-quarantine',
    'objectPath', upload.object_path, 'contentType', upload.content_type, 'expiresAt', upload.expires_at, 'status', state
  );
end;
$$;

revoke all on function public.reserve_inspection_evidence(uuid,uuid,text),
  public.inspection_evidence_receipt(uuid,uuid) from public, anon, authenticated;
grant execute on function public.reserve_inspection_evidence(uuid,uuid,text),
  public.inspection_evidence_receipt(uuid,uuid) to authenticated;

commit;
