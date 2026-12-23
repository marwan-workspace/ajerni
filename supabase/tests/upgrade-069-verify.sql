-- A drop/recreate, privilege change or missing table must fail this upgrade.
do $test$
begin
  if 9 <> (
    select count(*) from ajerni_disposable_fixture.before_069 old
    join pg_class c on c.oid = to_regclass(old.target)
    where c.oid = old.original_oid and c.relacl is not distinct from old.relacl
      and c.relrowsecurity = old.relrowsecurity
      and c.relforcerowsecurity = old.relforcerowsecurity
      and old.policies = (select count(*) from pg_policy where polrelid = c.oid)
  ) then raise exception '069 changed relation identity or access controls'; end if;
end
$test$;
drop table ajerni_disposable_fixture.before_069;
