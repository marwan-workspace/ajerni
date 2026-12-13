begin;

create table ajerni_internal.demo_agreement_documents (
  id uuid primary key default gen_random_uuid(),
  version_id uuid not null unique references public.contract_demo_review_copies(version_id) on delete cascade,
  pdf bytea check (octet_length(pdf) <= 1048576),
  issued_at timestamptz,
  sha256 text check (sha256 ~ '^[0-9a-f]{64}$'),
  check ((pdf is null and issued_at is null and sha256 is null)
      or (pdf is not null and issued_at is not null and sha256 is not null))
);

alter table ajerni_internal.demo_agreement_documents enable row level security;
revoke all on ajerni_internal.demo_agreement_documents from public, anon, authenticated, service_role;

create function public.reserve_demo_agreement_document(
  p_contract uuid, p_version uuid, p_actor uuid, p_sha256 text
) returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  doc ajerni_internal.demo_agreement_documents%rowtype;
  terms text;
  lessor_signed timestamptz;
  tenant_signed timestamptz;
begin
  perform ajerni_internal.require_current_demo_signing_version(p_contract, p_version, p_actor, p_sha256);
  select r.snapshot_text, lessor.signed_at, tenant.signed_at
    into terms, lessor_signed, tenant_signed
  from public.contracts c
  join public.contract_demo_review_copies r on r.version_id = p_version
  join ajerni_internal.demo_signature_events lessor
    on lessor.version_id = r.version_id and lessor.actor_id = c.lessor_id and lessor.sha256 = r.sha256
  join ajerni_internal.demo_signature_events tenant
    on tenant.version_id = r.version_id and tenant.actor_id = c.tenant_id and tenant.sha256 = r.sha256
  where c.id = p_contract;
  if not found then
    raise exception 'Both participants must sign the current version';
  end if;

  insert into ajerni_internal.demo_agreement_documents(version_id) values (p_version)
    on conflict (version_id) do nothing;
  select * into strict doc from ajerni_internal.demo_agreement_documents where version_id = p_version;

  if doc.pdf is not null then
    return jsonb_build_object('id', doc.id, 'pdfSha256', doc.sha256);
  end if;
  return jsonb_build_object('id', doc.id, 'snapshot', terms::jsonb,
    'lessorSignedAt', lessor_signed, 'tenantSignedAt', tenant_signed);
end;
$$;

create function public.issue_demo_agreement_document(
  p_contract uuid, p_version uuid, p_actor uuid, p_sha256 text, p_document uuid, p_pdf_base64 text
) returns text language plpgsql security definer set search_path = ''
as $$
declare
  doc ajerni_internal.demo_agreement_documents%rowtype;
  bytes bytea;
  digest text;
begin
  perform ajerni_internal.require_current_demo_signing_version(p_contract, p_version, p_actor, p_sha256);
  select * into doc from ajerni_internal.demo_agreement_documents
    where id = p_document and version_id = p_version;
  if not found then raise exception 'Document not found' using errcode = 'P0002'; end if;
  if doc.pdf is not null then return doc.sha256; end if;

  if p_pdf_base64 is null or length(p_pdf_base64) not between 8 and 1398104 then
    raise exception 'Invalid demo document length' using errcode = '23514';
  end if;
  bytes := decode(p_pdf_base64, 'base64');
  if octet_length(bytes) > 1048576 or substring(bytes from 1 for 5) <> decode('255044462d','hex') then
    raise exception 'Invalid demo PDF bytes' using errcode = '23514';
  end if;
  digest := encode(sha256(bytes), 'hex');
  update ajerni_internal.demo_agreement_documents
    set pdf = bytes, sha256 = digest, issued_at = clock_timestamp()
    where id = doc.id;
  return digest;
end;
$$;

create function public.read_demo_agreement_document(
  p_contract uuid, p_version uuid, p_actor uuid
) returns text language plpgsql stable security definer set search_path = ''
as $$
declare
  file_base64 text;
begin
  select encode(d.pdf, 'base64') into file_base64
  from ajerni_internal.demo_agreement_documents d
  join public.contract_versions v on v.id = d.version_id
  join public.contracts c on c.id = v.contract_id
  where v.id = p_version and c.id = p_contract and d.pdf is not null
    and p_actor in (c.lessor_id, c.tenant_id);
  if not found then raise exception 'Issued document not found' using errcode = 'P0002'; end if;
  return file_base64;
end;
$$;

create function public.verify_demo_agreement_document(p_document uuid)
returns text language sql stable security definer set search_path = ''
as $$
  select sha256 from ajerni_internal.demo_agreement_documents
  where id = p_document and issued_at is not null
$$;

revoke all on function public.reserve_demo_agreement_document(uuid,uuid,uuid,text),
  public.issue_demo_agreement_document(uuid,uuid,uuid,text,uuid,text),
  public.read_demo_agreement_document(uuid,uuid,uuid),
  public.verify_demo_agreement_document(uuid) from public, anon, authenticated, service_role;
grant execute on function public.reserve_demo_agreement_document(uuid,uuid,uuid,text),
  public.issue_demo_agreement_document(uuid,uuid,uuid,text,uuid,text),
  public.read_demo_agreement_document(uuid,uuid,uuid),
  public.verify_demo_agreement_document(uuid) to service_role;

commit;
