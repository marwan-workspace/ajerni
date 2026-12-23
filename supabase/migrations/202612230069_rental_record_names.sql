-- Rename in place. PostgreSQL keeps table OIDs, policies, grants and FK targets.
-- Existing RPC signatures and stored consent records remain compatible.
begin;
set local lock_timeout = '5s';
do $migration$
declare
  item record;
  dependent record;
  relation_oid oid;
  body text;
  new_name text;
begin
  for item in select * from (values
    ('public', 'contract_demo_review_copies', 'contract_review_copies'),
    ('ajerni_internal', 'demo_agreement_documents', 'agreement_documents'),
    ('ajerni_internal', 'demo_identity_cases', 'identity_cases'),
    ('ajerni_internal', 'demo_identity_reviewers', 'identity_reviewers'),
    ('ajerni_internal', 'demo_ownership_cases', 'ownership_cases'),
    ('ajerni_internal', 'demo_ownership_reviewers', 'ownership_reviewers'),
    ('ajerni_internal', 'demo_signature_events', 'signature_events'),
    ('ajerni_internal', 'demo_signing_challenges', 'signing_challenges'),
    ('ajerni_internal', 'demo_tenancy_activations', 'tenancy_activations')
  ) as names(namespace, old_name, new_name)
  loop
    relation_oid := format('%I.%I', item.namespace, item.old_name)::regclass;
    execute format('alter table %s rename to %I', relation_oid::regclass, item.new_name);
    -- Renaming PK and unique constraints also renames their backing indexes.
    for dependent in select conname from pg_constraint
      where conrelid = relation_oid and strpos(conname, item.old_name) > 0
    loop
      execute format('alter table %s rename constraint %I to %I', relation_oid::regclass,
        dependent.conname, replace(dependent.conname, item.old_name, item.new_name));
    end loop;
    for dependent in select polname from pg_policy
      where polrelid = relation_oid and strpos(polname, item.old_name) > 0
    loop
      execute format('alter policy %I on %s rename to %I', dependent.polname,
        relation_oid::regclass, replace(dependent.polname, item.old_name, item.new_name));
    end loop;
    for dependent in select indexrelid, relname from pg_index
      join pg_class on oid = indexrelid where indrelid = relation_oid
        and strpos(relname, 'demo_') > 0
    loop
      new_name := replace(dependent.relname, 'demo_', '');
      execute format('alter index %s rename to %I', dependent.indexrelid::regclass, new_name);
    end loop;
    -- PL/pgSQL source (including %rowtype) is text. Recompile only application
    -- functions owned by the migration role, preserving attributes and ACLs.
    for dependent in select p.oid from pg_proc p
      join pg_namespace n on n.oid = p.pronamespace
      where n.nspname in ('public','ajerni_internal') and p.prokind = 'f'
        and p.proowner = (select oid from pg_roles where rolname = current_user)
        and strpos(p.prosrc, item.old_name) > 0
    loop
      body := pg_get_functiondef(dependent.oid);
      execute replace(body, item.old_name, item.new_name);
    end loop;
    if exists (select from pg_proc p join pg_namespace n on n.oid = p.pronamespace
      where n.nspname in ('public','ajerni_internal') and strpos(p.prosrc, item.old_name) > 0)
    then raise exception 'Unresolved function dependency on %', item.old_name;
    end if;
  end loop;
end
$migration$;
notify pgrst, 'reload schema';
commit;
