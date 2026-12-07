-- Disposable PostgreSQL harness. This is not Supabase Storage and never stores bytes.
-- Do not apply this fixture to any hosted Supabase project.
create schema storage;
create table storage.buckets (
  id text primary key,
  name text not null unique,
  public boolean not null default false,
  file_size_limit bigint,
  allowed_mime_types text[]
);
create table storage.objects (
  id uuid primary key default gen_random_uuid(),
  bucket_id text not null references storage.buckets(id),
  name text not null,
  unique (bucket_id, name)
);
alter table storage.buckets enable row level security;
alter table storage.objects enable row level security;
grant usage on schema storage to anon, authenticated;
grant select, insert, update, delete on storage.buckets, storage.objects to anon, authenticated;

create function storage.allow_only_operation(p_operation text)
returns boolean language sql stable
as $$
  select coalesce(nullif(current_setting('fixture.storage_operation', true), '') = p_operation, false)
$$;
