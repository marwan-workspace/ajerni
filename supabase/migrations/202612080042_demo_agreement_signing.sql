begin;

create table ajerni_internal.demo_signing_challenges (
  id uuid not null unique,
  contract_id uuid not null,
  version_id uuid not null,
  actor_id uuid not null references public.profiles(id) on delete cascade,
  code_mac text not null check (code_mac ~ '^[0-9a-f]{64}$'),
  issued_at timestamptz not null,
  attempts integer not null default 0 check (attempts between 0 and 5),
  primary key (contract_id, actor_id),
  foreign key (contract_id, version_id)
    references public.contract_versions(contract_id, id) on delete cascade
);
create index demo_signing_challenge_issuer_idx
  on ajerni_internal.demo_signing_challenges (actor_id, issued_at desc);

create table ajerni_internal.demo_signature_events (
  version_id uuid not null references public.contract_demo_review_copies(version_id) on delete cascade,
  actor_id uuid not null references public.profiles(id) on delete cascade,
  challenge_id uuid not null unique,
  sha256 text not null check (sha256 ~ '^[0-9a-f]{64}$'),
  consent_version text not null check (consent_version = 'demo-rental-signing-en-ar-v1'),
  signed_at timestamptz not null default now(),
  primary key (version_id, actor_id)
);

alter table ajerni_internal.demo_signing_challenges enable row level security;
alter table ajerni_internal.demo_signature_events enable row level security;
revoke all on ajerni_internal.demo_signing_challenges, ajerni_internal.demo_signature_events
  from public, anon, authenticated, service_role;

create function ajerni_internal.require_current_demo_signing_version(
  p_contract uuid, p_version uuid, p_actor uuid, p_sha256 text
) returns void language plpgsql security definer set search_path = ''
as $$
declare
  valid_draft boolean;
begin
  select c.status = 'draft' and c.agreement_type = 'rent' into valid_draft
  from public.contracts c
  where c.id = p_contract and p_actor in (c.lessor_id, c.tenant_id)
  for update;
  if not found then
    raise exception 'Contract not found' using errcode = 'P0002';
  end if;

  if not valid_draft or not exists (
    select 1 from public.contract_versions v
    join public.contract_demo_review_copies r on r.version_id = v.id
    where v.contract_id = p_contract and v.id = p_version and r.sha256 = p_sha256
      and v.version_no = (select max(other.version_no) from public.contract_versions other
        where other.contract_id = p_contract)
  ) then
    raise exception 'The current frozen version is required';
  end if;
end;
$$;

create function public.issue_demo_signing_challenge(
  p_contract uuid, p_version uuid, p_actor uuid, p_sha256 text, p_challenge uuid, p_mac text
) returns void language plpgsql security definer set search_path = ''
as $$
declare
  issued timestamptz;
begin
  perform ajerni_internal.require_current_demo_signing_version(p_contract, p_version, p_actor, p_sha256);
  if exists (select 1 from ajerni_internal.demo_signature_events
    where version_id = p_version and actor_id = p_actor) then
    raise exception 'The participant already signed this version';
  end if;

  -- The sender controls only their own captured mailbox. Bound issuance across their contracts.
  perform pg_advisory_xact_lock(hashtextextended('demo-signing-mail:' || p_actor::text, 0));
  issued := clock_timestamp();
  if exists (select 1 from ajerni_internal.demo_signing_challenges
    where actor_id = p_actor and issued_at > issued - interval '1 minute') then
    raise exception 'Signing code requested too recently' using errcode = 'PT429';
  end if;
  insert into ajerni_internal.demo_signing_challenges
    (id, contract_id, version_id, actor_id, code_mac, issued_at)
  values (p_challenge, p_contract, p_version, p_actor, p_mac, issued)
  on conflict (contract_id, actor_id) do update set
    id = excluded.id,
    version_id = excluded.version_id,
    code_mac = excluded.code_mac,
    issued_at = excluded.issued_at,
    attempts = 0;
end;
$$;

create function public.confirm_demo_signing_challenge(
  p_contract uuid, p_version uuid, p_actor uuid, p_sha256 text, p_challenge uuid, p_mac text, p_consent boolean
) returns boolean language plpgsql security definer set search_path = ''
as $$
declare
  challenge ajerni_internal.demo_signing_challenges%rowtype;
begin
  if p_consent is distinct from true then
    raise exception 'Consent is required' using errcode = '23514';
  end if;
  perform ajerni_internal.require_current_demo_signing_version(p_contract, p_version, p_actor, p_sha256);

  select * into challenge from ajerni_internal.demo_signing_challenges
  where id = p_challenge and contract_id = p_contract and version_id = p_version and actor_id = p_actor;
  if not found then return false; end if;

  if exists (select 1 from ajerni_internal.demo_signature_events
    where version_id = p_version and actor_id = p_actor and challenge_id = p_challenge) then
    return challenge.code_mac = p_mac;
  end if;
  if challenge.issued_at <= clock_timestamp() - interval '5 minutes' or challenge.attempts >= 5 then
    return false;
  end if;
  if challenge.code_mac is distinct from p_mac then
    update ajerni_internal.demo_signing_challenges set attempts = attempts + 1 where id = p_challenge;
    return false;
  end if;

  insert into ajerni_internal.demo_signature_events (version_id, actor_id, challenge_id, sha256, consent_version)
  values (p_version, p_actor, p_challenge, p_sha256, 'demo-rental-signing-en-ar-v1');
  return true;
end;
$$;

create function public.read_demo_signing_status(p_contract uuid, p_version uuid, p_actor uuid)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
  status jsonb;
begin
  select jsonb_build_object(
    'yourSignedAt', mine.signed_at,
    'otherSignedAt', counterpart.signed_at
  ) into status
  from public.contracts c
  join public.contract_versions v on v.contract_id = c.id
  join public.contract_demo_review_copies r on r.version_id = v.id
  left join ajerni_internal.demo_signature_events mine on mine.version_id = v.id and mine.actor_id = p_actor
  left join ajerni_internal.demo_signature_events counterpart on counterpart.version_id = v.id
    and counterpart.actor_id = case when c.lessor_id = p_actor then c.tenant_id else c.lessor_id end
  where c.id = p_contract and v.id = p_version and c.agreement_type = 'rent'
    and p_actor in (c.lessor_id, c.tenant_id);
  if not found then
    raise exception 'Frozen rental draft not found' using errcode = 'P0002';
  end if;
  return status;
end;
$$;

revoke all on function ajerni_internal.require_current_demo_signing_version(uuid,uuid,uuid,text)
  from public, anon, authenticated, service_role;
revoke all on function public.issue_demo_signing_challenge(uuid,uuid,uuid,text,uuid,text),
  public.confirm_demo_signing_challenge(uuid,uuid,uuid,text,uuid,text,boolean),
  public.read_demo_signing_status(uuid,uuid,uuid) from public, anon, authenticated, service_role;
grant execute on function public.issue_demo_signing_challenge(uuid,uuid,uuid,text,uuid,text),
  public.confirm_demo_signing_challenge(uuid,uuid,uuid,text,uuid,text,boolean),
  public.read_demo_signing_status(uuid,uuid,uuid) to service_role;

commit;
